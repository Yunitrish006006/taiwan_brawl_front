package com.yunitrish.taiwanbrawl

import com.google.android.gms.tasks.Tasks
import com.google.android.play.core.splitinstall.SplitInstallManagerFactory
import com.google.android.play.core.splitinstall.SplitInstallRequest
import com.google.android.play.core.splitinstall.SplitInstallSessionState
import com.google.android.play.core.splitinstall.SplitInstallStateUpdatedListener
import com.google.android.play.core.splitinstall.model.SplitInstallSessionStatus
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

class GameDownloadChannel(private val activity: MainActivity, messenger: BinaryMessenger) {
    private val manager = SplitInstallManagerFactory.create(activity)
    private val channel = MethodChannel(messenger, "taiwan_brawl/game_download")
    private val listener = SplitInstallStateUpdatedListener { state ->
        if (state.status() == SplitInstallSessionStatus.REQUIRES_USER_CONFIRMATION) {
            @Suppress("DEPRECATION")
            manager.startConfirmationDialogForResult(state, activity, 4518)
        }
        channel.invokeMethod("state", toMap(state))
    }

    init {
        manager.registerListener(listener)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "installed" -> result.success(manager.installedModules.toList())
                "sessions" -> manager.sessionStates
                    .addOnSuccessListener { states -> result.success(states.map(::toMap)) }
                    .addOnFailureListener { error -> result.error("sessions", error.message, null) }
                "install" -> {
                    val modules = call.argument<List<String>>("modules")
                    if (modules.isNullOrEmpty()) {
                        result.error("invalid_modules", "No modules specified", null)
                    } else {
                        val request = SplitInstallRequest.newBuilder()
                        modules.forEach(request::addModule)
                        manager.startInstall(request.build())
                            .addOnSuccessListener { session -> result.success(session) }
                            .addOnFailureListener { error -> result.error("install", error.message, null) }
                    }
                }
                "uninstall" -> {
                    val modules = call.argument<List<String>>("modules")
                    if (modules.isNullOrEmpty()) {
                        result.error("invalid_modules", "No modules specified", null)
                    } else {
                        manager.sessionStates.addOnSuccessListener { states ->
                            val activeStatuses = setOf(
                                SplitInstallSessionStatus.PENDING,
                                SplitInstallSessionStatus.DOWNLOADING,
                                SplitInstallSessionStatus.DOWNLOADED,
                                SplitInstallSessionStatus.REQUIRES_USER_CONFIRMATION,
                                SplitInstallSessionStatus.INSTALLING
                            )
                            val cancellations = states.filter { state ->
                                state.status() in activeStatuses &&
                                    state.moduleNames().any { it in modules } &&
                                    state.moduleNames().all { it in modules }
                            }.map { state -> manager.cancelInstall(state.sessionId()) }
                            Tasks.whenAllComplete(cancellations).addOnCompleteListener {
                                manager.deferredUninstall(modules)
                                    .addOnSuccessListener { result.success(null) }
                                    .addOnFailureListener { error ->
                                        result.error("uninstall", error.message, null)
                                    }
                            }
                        }.addOnFailureListener { error ->
                            result.error("sessions", error.message, null)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    fun dispose() {
        manager.unregisterListener(listener)
        channel.setMethodCallHandler(null)
    }

    private fun toMap(state: SplitInstallSessionState): Map<String, Any> = mapOf(
        "modules" to state.moduleNames(),
        "status" to state.status(),
        "downloaded" to state.bytesDownloaded(),
        "total" to state.totalBytesToDownload(),
        "error" to state.errorCode()
    )
}
