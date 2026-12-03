package com.yunitrish.taiwanbrawl

import android.content.Context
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
    private val removalPreferences = activity.getSharedPreferences(
        "game_module_removals", Context.MODE_PRIVATE
    )

    private fun updateRemovalRecords(modules: Collection<String>, pending: Boolean) {
        val waiting = removalPreferences.getStringSet("pending", emptySet())!!.toMutableSet()
        val removed = removalPreferences.getStringSet("removed", emptySet())!!.toMutableSet()
        if (pending) {
            waiting.addAll(modules)
            removed.removeAll(modules.toSet())
        } else {
            waiting.removeAll(modules.toSet())
            removed.removeAll(modules.toSet())
        }
        removalPreferences.edit().putStringSet("pending", waiting)
            .putStringSet("removed", removed).commit()
    }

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
                "removalStatus" -> manager.sessionStates
                    .addOnSuccessListener { states ->
                        val activeStatuses = setOf(
                            SplitInstallSessionStatus.PENDING,
                            SplitInstallSessionStatus.DOWNLOADING,
                            SplitInstallSessionStatus.DOWNLOADED,
                            SplitInstallSessionStatus.REQUIRES_USER_CONFIRMATION,
                            SplitInstallSessionStatus.INSTALLING,
                            SplitInstallSessionStatus.CANCELING
                        )
                        val active = states.filter { it.status() in activeStatuses }
                            .flatMap { it.moduleNames() }.toSet()
                        val installed = manager.installedModules
                        val waiting = removalPreferences.getStringSet("pending", emptySet())!!.toMutableSet()
                        val removed = removalPreferences.getStringSet("removed", emptySet())!!.toMutableSet()
                        val completed = waiting.filter { it !in installed && it !in active }
                        waiting.removeAll(completed.toSet())
                        removed.addAll(completed)
                        removalPreferences.edit().putStringSet("pending", waiting)
                            .putStringSet("removed", removed).commit()
                        result.success(mapOf(
                            "installed" to installed.toList(),
                            "pending" to waiting.toList(),
                            "removed" to removed.toList()
                        ))
                    }
                    .addOnFailureListener { error -> result.error("sessions", error.message, null) }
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
                            .addOnSuccessListener { session ->
                                updateRemovalRecords(modules, false)
                                result.success(session)
                            }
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
                                    .addOnSuccessListener {
                                        updateRemovalRecords(modules, true)
                                        result.success(null)
                                    }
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
