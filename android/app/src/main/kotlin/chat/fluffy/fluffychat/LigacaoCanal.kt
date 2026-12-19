package chat.fluffy.fluffychat

import android.annotation.SuppressLint
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import androidx.core.app.NotificationManagerCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** Conversa entre o Dart e a ligação, e atalhos para os ajustes do celular. */
object LigacaoCanal {
    var canal: MethodChannel? = null
        private set

    // Telas de "iniciar automaticamente" de cada fabricante. Nenhuma é oficial: se não
    // abrir, cai nos detalhes do app.
    private val telasDeInicio = mapOf(
        "xiaomi" to listOf(
            "com.miui.securitycenter" to "com.miui.permcenter.autostart.AutoStartManagementActivity",
        ),
        "huawei" to listOf(
            "com.huawei.systemmanager" to "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity",
        ),
        "honor" to listOf(
            "com.hihonor.systemmanager" to "com.hihonor.systemmanager.startupmgr.ui.StartupNormalAppListActivity",
        ),
        "oppo" to listOf(
            "com.coloros.safecenter" to "com.coloros.safecenter.permission.startup.StartupAppListActivity",
            "com.oplus.safecenter" to "com.oplus.safecenter.permission.startup.StartupAppListActivity",
        ),
        "vivo" to listOf(
            "com.vivo.permissionmanager" to "com.vivo.permissionmanager.activity.BgStartUpManagerActivity",
        ),
        "samsung" to listOf(
            "com.samsung.android.lool" to "com.samsung.android.sm.battery.ui.BatteryActivity",
        ),
    )

    private fun marca(): String = when (val m = Build.MANUFACTURER.lowercase()) {
        "redmi", "poco" -> "xiaomi"
        "realme", "oneplus" -> "oppo"
        else -> m
    }

    fun registra(engine: FlutterEngine, c: Context) {
        val novo = MethodChannel(engine.dartExecutor.binaryMessenger, "wave/ligacao")
        novo.setMethodCallHandler { chamada, resposta ->
            when (chamada.method) {
                "liga" -> {
                    Ligacao.guarda(c, true)
                    resposta.success(Ligacao.inicia(c))
                }
                "desliga" -> {
                    Ligacao.guarda(c, false)
                    Ligacao.para(c)
                    resposta.success(null)
                }
                "segura" -> {
                    Ligacao.segura(c, (chamada.argument<Int>("ms") ?: 20_000).toLong())
                    resposta.success(null)
                }
                "estado" -> resposta.success(
                    mapOf(
                        "ligada" to LigacaoService.rodando,
                        "avisos" to NotificationManagerCompat.from(c).areNotificationsEnabled(),
                        "bateria" to (c.getSystemService(Context.POWER_SERVICE) as PowerManager)
                            .isIgnoringBatteryOptimizations(c.packageName),
                        "marca" to marca(),
                        "temInicio" to telasDeInicio.containsKey(marca()),
                    ),
                )
                "abreAvisos" -> resposta.success(
                    abre(
                        c,
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(Settings.EXTRA_APP_PACKAGE, c.packageName)
                        } else {
                            detalhes(c)
                        },
                    ) || abre(c, detalhes(c)),
                )
                "abreBateria" -> resposta.success(abreBateria(c))
                "abreInicio" -> resposta.success(
                    telasDeInicio[marca()].orEmpty().any { (pacote, tela) ->
                        abre(c, Intent().setComponent(ComponentName(pacote, tela)))
                    } || abre(c, detalhes(c)),
                )
                "abi" -> resposta.success(Build.SUPPORTED_ABIS.first())
                "podeInstalar" -> resposta.success(
                    Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                        c.packageManager.canRequestPackageInstalls(),
                )
                "abreInstalar" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        c.startActivity(
                            Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:" + c.packageName),
                            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                        )
                    }
                    resposta.success(null)
                }
                "instala" -> {
                    val caminho = chamada.argument<String>("caminho")!!
                    Thread {
                        try {
                            Instalador.instala(c, File(caminho))
                        } catch (e: Exception) {
                            Log.w("WaveInstala", "Não instalou", e)
                        }
                    }.start()
                    resposta.success(null)
                }
                else -> resposta.notImplemented()
            }
        }
        canal = novo
    }

    @SuppressLint("BatteryLife")
    private fun abreBateria(c: Context) = abre(
        c,
        Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:${c.packageName}")),
    ) || abre(c, Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)) || abre(c, detalhes(c))

    private fun detalhes(c: Context) =
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${c.packageName}"))

    private fun abre(c: Context, i: Intent): Boolean = try {
        c.startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (_: Exception) {
        false
    }
}
