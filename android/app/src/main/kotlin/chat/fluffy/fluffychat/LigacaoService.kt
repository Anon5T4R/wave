package chat.fluffy.fluffychat

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.ConnectivityManager
import android.net.Network
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log
import androidx.core.app.NotificationCompat

/**
 * Mantém o Wave ligado ao servidor da família com a tela fechada, sem Google.
 * Segura o processo e o motor do Flutter; quem conversa com o servidor é o Dart
 * (lib/utils/ligacao_propria.dart).
 */
class LigacaoService : Service() {

    private var escutaRede: ConnectivityManager.NetworkCallback? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            mostraAviso()
        } catch (e: Exception) {
            // O Android pode recusar o início em segundo plano; o alarme tenta de novo.
            Log.w(TAG, "Serviço recusado", e)
            Ligacao.agenda(this, Ligacao.INTERVALO_MS)
            stopSelf()
            return START_NOT_STICKY
        }
        if (!Ligacao.ligada(this)) {
            stopSelf()
            return START_NOT_STICKY
        }
        rodando = true
        Ligacao.segura(this, 20_000)
        MainActivity.provideRunningEngine(applicationContext)
        escutaRede()
        Ligacao.agenda(this, Ligacao.INTERVALO_MS)
        Ligacao.acorda()
        return START_STICKY
    }

    // Alguns celulares matam o app ao tirá-lo dos recentes: volta em seguida.
    override fun onTaskRemoved(rootIntent: Intent?) {
        if (!Ligacao.ligada(this)) return
        Ligacao.agenda(this, 5_000)
        // Wave: fechar pelos recentes reinicia o app de verdade. Como este
        // serviço segura o processo e o motor do Flutter, sem isso um defeito
        // (tela preta, ligação presa) continuava igual ao abrir de novo.
        val c = applicationContext
        Handler(Looper.getMainLooper()).postDelayed({
            if (MainActivity.telasAbertas > 0) return@postDelayed // já reabriram
            val livre = (c.getSystemService(Context.POWER_SERVICE) as PowerManager)
                .isIgnoringBatteryOptimizations(c.packageName)
            if (livre) {
                // Sem restrição de bateria o Android deixa o serviço voltar
                // sozinho (e o alarme acima garante): derruba tudo.
                android.os.Process.killProcess(android.os.Process.myPid())
            } else {
                // Com restrição o serviço poderia não voltar e os avisos
                // parariam: troca só o motor do Flutter.
                MainActivity.reiniciaMotor(c)
            }
        }, 700)
    }

    override fun onDestroy() {
        rodando = false
        escutaRede?.let {
            (getSystemService(CONNECTIVITY_SERVICE) as ConnectivityManager).unregisterNetworkCallback(it)
        }
        escutaRede = null
        if (Ligacao.ligada(this)) Ligacao.agenda(this, 5_000)
        super.onDestroy()
    }

    private fun mostraAviso() {
        val pt = resources.configuration.locales[0].language == "pt"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val canal = NotificationChannel(
                CANAL,
                if (pt) "Ligação com o servidor" else "Server connection",
                NotificationManager.IMPORTANCE_MIN,
            )
            canal.setShowBadge(false)
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).createNotificationChannel(canal)
        }
        val abre = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE,
        )
        val aviso: Notification = NotificationCompat.Builder(this, CANAL)
            .setSmallIcon(R.drawable.notifications_icon)
            .setContentTitle(if (pt) "Wave ligado" else "Wave is on")
            .setContentText(if (pt) "Pronto para receber mensagens" else "Ready to receive messages")
            .setContentIntent(abre)
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .setOngoing(true)
            .setShowWhen(false)
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(ID, aviso, ServiceInfo.FOREGROUND_SERVICE_TYPE_REMOTE_MESSAGING)
        } else {
            startForeground(ID, aviso)
        }
    }

    private fun escutaRede() {
        if (escutaRede != null) return
        val escuta = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                Ligacao.segura(applicationContext, 20_000)
                Ligacao.acorda()
            }
        }
        (getSystemService(CONNECTIVITY_SERVICE) as ConnectivityManager).registerDefaultNetworkCallback(escuta)
        escutaRede = escuta
    }

    companion object {
        const val TAG = "WaveLigacao"
        const val CANAL = "ligacao"
        const val ID = 7301

        @Volatile
        var rodando = false
    }
}

/** Celular ligado, app atualizado ou hora de conferir se a ligação continua de pé. */
class LigacaoReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (!Ligacao.ligada(context)) return
        Ligacao.segura(context, 20_000)
        Ligacao.inicia(context)
    }
}

object Ligacao {
    const val INTERVALO_MS = 10 * 60_000L
    private const val ARQUIVO = "ligacao"
    private val principal = Handler(Looper.getMainLooper())
    private var trava: PowerManager.WakeLock? = null

    fun ligada(c: Context) =
        c.getSharedPreferences(ARQUIVO, Context.MODE_PRIVATE).getBoolean("ligada", false)

    fun guarda(c: Context, valor: Boolean) =
        c.getSharedPreferences(ARQUIVO, Context.MODE_PRIVATE).edit().putBoolean("ligada", valor).apply()

    fun inicia(c: Context): Boolean = try {
        androidx.core.content.ContextCompat.startForegroundService(c, Intent(c, LigacaoService::class.java))
        true
    } catch (e: Exception) {
        Log.w(LigacaoService.TAG, "Não deu para iniciar agora", e)
        agenda(c, INTERVALO_MS)
        false
    }

    fun para(c: Context) {
        alarmes(c).cancel(alarme(c))
        c.stopService(Intent(c, LigacaoService::class.java))
    }

    /** Segura o processador por pouco tempo, para terminar de baixar e mostrar a mensagem. */
    @Synchronized
    fun segura(c: Context, ms: Long) {
        val t = trava ?: (c.applicationContext.getSystemService(Context.POWER_SERVICE) as PowerManager)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "wave:ligacao")
            .also { it.setReferenceCounted(false); trava = it }
        t.acquire(ms)
    }

    fun agenda(c: Context, ms: Long) = alarmes(c).setAndAllowWhileIdle(
        AlarmManager.ELAPSED_REALTIME_WAKEUP, SystemClock.elapsedRealtime() + ms, alarme(c),
    )

    fun acorda() {
        principal.post { LigacaoCanal.canal?.invokeMethod("acorda", null) }
    }

    private fun alarmes(c: Context) = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun alarme(c: Context) = PendingIntent.getBroadcast(
        c, 0, Intent(c, LigacaoReceiver::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
}
