package chat.fluffy.fluffychat

import io.flutter.embedding.android.FlutterFragment
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor.DartEntrypoint

import android.content.Context
import android.os.Bundle

class MainActivity : FlutterFragmentActivity() {

    override fun attachBaseContext(base: Context) {
        super.attachBaseContext(base)
    }

    // Wave: conta as telas abertas, para o LigacaoService saber se o app foi
    // mesmo fechado antes de reiniciá-lo.
    override fun onCreate(savedInstanceState: Bundle?) {
        telasAbertas++
        super.onCreate(savedInstanceState)
    }

    override fun onDestroy() {
        telasAbertas--
        super.onDestroy()
    }


    override fun provideFlutterEngine(context: Context): FlutterEngine? {
        return provideEngine(getApplicationContext())
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        // do nothing, because the engine was been configured in provideEngine
    }

    // Prevent Flutter engine gets destroyed on back button close.
    override fun createFlutterFragment(): FlutterFragment =
        super.createFlutterFragment().apply {
            arguments?.putBoolean("destroy_engine_with_fragment", false)
        }

    companion object {
        var engine: FlutterEngine? = null

        @Volatile
        var telasAbertas = 0

        /** Troca o motor do Flutter por um novo, sem derrubar o processo. */
        fun reiniciaMotor(context: Context) {
            val velho = engine ?: return
            engine = null
            try {
                velho.destroy()
            } catch (e: Exception) {
                android.util.Log.w("WaveLigacao", "Motor antigo não fechou direito", e)
            }
            provideRunningEngine(context)
        }
        fun provideEngine(context: Context): FlutterEngine {
            val eng = engine ?: FlutterEngine(context, emptyArray(), true, false)
                .also { LigacaoCanal.registra(it, context.applicationContext) }
            engine = eng
            return eng
        }

        // Make push services run in the same engine.
        // https://codeberg.org/UnifiedPush/flutter-connector/src/branch/main/unifiedpush_android/android/src/main/kotlin/org/unifiedpush/flutter/connector/UnifiedPushService.kt#L17-L32
        fun provideRunningEngine(context: Context): FlutterEngine {
            var eng = engine
            if (eng == null) {
                eng = provideEngine(context)
                eng.getLocalizationPlugin().sendLocalesToFlutter(
                    context.getResources().getConfiguration())
                eng.getDartExecutor().executeDartEntrypoint(
                    DartEntrypoint.createDefault())
            }
            return eng
        }
    }
}
