package com.services.khadamat

import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.GeneratedPluginRegistrant
import android.os.Build;
import android.view.WindowManager
import android.util.Log;
import com.google.android.gms.maps.MapsInitializer
import com.google.android.gms.maps.MapsInitializer.Renderer
import com.google.android.gms.maps.OnMapsSdkInitializedCallback
import com.google.android.gms.wallet.IsReadyToPayRequest
import com.google.android.gms.wallet.Wallet
import com.google.android.gms.wallet.WalletConstants
import io.flutter.embedding.android.FlutterFragmentActivity
import android.content.Context
import android.view.View
import com.google.android.gms.common.api.CommonStatusCodes
import com.google.android.gms.wallet.contract.ApiTaskResult
import com.google.android.gms.wallet.contract.TaskResultContracts
import com.google.android.gms.wallet.PaymentData
import com.google.android.gms.wallet.PaymentDataRequest
import com.google.android.gms.wallet.button.ButtonConstants
import com.google.android.gms.wallet.button.ButtonOptions
import com.google.android.gms.wallet.button.PayButton
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

class MainActivity : FlutterFragmentActivity(), OnMapsSdkInitializedCallback {
    override
    fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState);
        MapsInitializer.initialize(applicationContext, Renderer.LATEST, this)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "khidma/google_pay")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isReady" -> isGooglePayReady(call.argument<Boolean>("test") == true) { result.success(it) }
                    "pay" -> payWithGooglePay(
                        call.argument<String>("request") ?: "",
                        call.argument<Boolean>("test") == true,
                        result
                    )
                    else -> result.notImplemented()
                }
            }
        flutterEngine.platformViewsController.registry.registerViewFactory(
            "khidma/google_pay_button",
            GooglePayButtonFactory(flutterEngine.dartExecutor.binaryMessenger)
        )
    }

    private var pendingPay: MethodChannel.Result? = null

    /// Opens Google's payment sheet. Answers with Google's PaymentData JSON, or
    /// the error "cancelled" when the customer closed the sheet.
    private fun payWithGooglePay(request: String, test: Boolean, result: MethodChannel.Result) {
        if (pendingPay != null) {
            result.error("busy", "A Google Pay sheet is already open", null)
            return
        }
        try {
            val options = Wallet.WalletOptions.Builder()
                .setEnvironment(
                    if (test) WalletConstants.ENVIRONMENT_TEST
                    else WalletConstants.ENVIRONMENT_PRODUCTION
                )
                .build()
            val task = Wallet.getPaymentsClient(this, options)
                .loadPaymentData(PaymentDataRequest.fromJson(request))
            pendingPay = result
            task.addOnCompleteListener { done ->
                try {
                    payLauncher.launch(done)
                } catch (e: Exception) {
                    Log.w("GooglePay", "loadPaymentData failed", e)
                    pendingPay = null
                    result.error("failed", e.message, null)
                }
            }
        } catch (e: Exception) {
            Log.w("GooglePay", "loadPaymentData failed", e)
            pendingPay = null
            result.error("failed", e.message, null)
        }
    }

    // Registered before the activity starts, as Android requires.
    private val payLauncher = registerForActivityResult(
        TaskResultContracts.GetPaymentDataResult()
    ) { answer: ApiTaskResult<PaymentData> ->
        val result = pendingPay ?: return@registerForActivityResult
        pendingPay = null
        when (answer.status.statusCode) {
            CommonStatusCodes.SUCCESS -> {
                val json = answer.result?.toJson()
                if (json != null) result.success(json) else result.error("failed", "No payment data", null)
            }
            CommonStatusCodes.CANCELED -> result.error("cancelled", null, null)
            else -> {
                Log.w("GooglePay", "loadPaymentData error " + answer.status.statusCode)
                result.error("failed", answer.status.statusMessage, answer.status.statusCode)
            }
        }
    }

    /// Whether the customer has a card in Google Pay; not asked in test mode, where
    /// Google brings its own test cards. The card types match the
    /// AFS payment page.
    private fun isGooglePayReady(test: Boolean, answer: (Boolean) -> Unit) {
        try {
            val options = Wallet.WalletOptions.Builder()
                .setEnvironment(
                    if (test) WalletConstants.ENVIRONMENT_TEST
                    else WalletConstants.ENVIRONMENT_PRODUCTION
                )
                .build()
            val request = IsReadyToPayRequest.fromJson(
                """{"apiVersion":2,"apiVersionMinor":0,"existingPaymentMethodRequired":${!test},
                "allowedPaymentMethods":[{"type":"CARD","parameters":{
                "allowedAuthMethods":["PAN_ONLY","CRYPTOGRAM_3DS"],
                "allowedCardNetworks":["MASTERCARD","VISA"]}}]}"""
            )
            Wallet.getPaymentsClient(this, options).isReadyToPay(request)
                .addOnCompleteListener { task ->
                    if (!task.isSuccessful) Log.w("GooglePay", "isReadyToPay failed", task.exception)
                    answer(task.isSuccessful && task.result == true)
                }
        } catch (e: Exception) {
            Log.w("GooglePay", "isReadyToPay failed", e)
            answer(false)
        }
    }

    override fun onMapsSdkInitialized(renderer: MapsInitializer.Renderer) {
        when (renderer) {
            Renderer.LATEST -> Log.d(
                "NewRendererLog",
                "The latest version of the renderer is used."
            )
            Renderer.LEGACY -> Log.d(
                "NewRendererLog",
                "The legacy version of the renderer is used."
            )
        }
    }
}

/// Google's own Google Pay button (PayButton API), shown by Flutter as a
/// platform view. Taps go back to Dart on "khidma/google_pay_button_<id>".
class GooglePayButtonFactory(private val messenger: BinaryMessenger) :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        @Suppress("UNCHECKED_CAST")
        val params = args as? Map<String, Any?> ?: emptyMap()
        return GooglePayButtonView(context, MethodChannel(messenger, "khidma/google_pay_button_$viewId"), params)
    }
}

class GooglePayButtonView(
    context: Context,
    private val channel: MethodChannel,
    params: Map<String, Any?>
) : PlatformView {
    private val button = PayButton(context)

    init {
        val radius = ((params["radius"] as? Number)?.toFloat() ?: 9f) * context.resources.displayMetrics.density
        button.initialize(
            ButtonOptions.newBuilder()
                .setButtonTheme(ButtonConstants.ButtonTheme.DARK)
                .setButtonType(ButtonConstants.ButtonType.PAY)
                .setCornerRadius(radius.toInt())
                .setAllowedPaymentMethods(params["allowedPaymentMethods"] as? String ?: "[]")
                .build()
        )
        button.setOnClickListener { channel.invokeMethod("tap", null) }
    }

    override fun getView(): View = button

    override fun dispose() {
        button.setOnClickListener(null)
    }
}
