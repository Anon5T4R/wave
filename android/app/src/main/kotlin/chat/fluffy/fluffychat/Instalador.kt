package chat.fluffy.fluffychat

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.os.Build
import android.util.Log
import android.widget.Toast
import java.io.File

/** Instala a versão nova do próprio Wave (baixada por lib/utils/atualizacao.dart). */
object Instalador {
    fun instala(c: Context, apk: File) {
        val instalador = c.packageManager.packageInstaller
        val pedido = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
        pedido.setAppPackageName(c.packageName)
        pedido.setSize(apk.length())
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            // Onde o Android deixar, atualiza sem perguntar de novo.
            pedido.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
        }
        val id = instalador.createSession(pedido)
        instalador.openSession(id).use { sessao ->
            sessao.openWrite("wave", 0, apk.length()).use { saida ->
                apk.inputStream().use { it.copyTo(saida) }
                sessao.fsync(saida)
            }
            val aviso = PendingIntent.getBroadcast(
                c, id, Intent(c, InstaladorReceiver::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or
                    (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0),
            )
            sessao.commit(aviso.intentSender)
        }
    }
}

/** O Android responde aqui: pede a confirmação da pessoa ou conta como terminou. */
class InstaladorReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val estado = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
        if (estado == PackageInstaller.STATUS_PENDING_USER_ACTION) {
            @Suppress("DEPRECATION")
            val confirma = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT) ?: return
            context.startActivity(confirma.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } else if (estado != PackageInstaller.STATUS_SUCCESS) {
            Log.w("WaveInstala", "Estado $estado: ${intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE)}")
            val pt = context.resources.configuration.locales[0].language == "pt"
            Toast.makeText(
                context,
                if (pt) "A atualização do Wave não foi instalada. Abra o Wave para tentar de novo."
                else "The Wave update was not installed. Open Wave to try again.",
                Toast.LENGTH_LONG,
            ).show()
        }
    }
}
