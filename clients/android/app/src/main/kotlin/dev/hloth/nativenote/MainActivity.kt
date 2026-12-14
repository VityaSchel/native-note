package dev.hloth.nativenote

import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.KeyEvent
import android.view.KeyboardShortcutGroup
import android.view.KeyboardShortcutInfo
import android.view.Menu
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import dev.hloth.nativenote.model.AppModel
import dev.hloth.nativenote.model.SyncStatus
import dev.hloth.nativenote.ui.NativeNoteApp
import dev.hloth.nativenote.ui.NativeNoteTheme

class MainActivity : ComponentActivity() {
	companion object {
		const val ACTION_NEW_NOTE = "dev.hloth.nativenote.action.NEW_NOTE"

		fun sharedText(intent: Intent): String? {
			if (intent.type?.startsWith("text/") != true) return null
			val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
			val subject = intent.getStringExtra(Intent.EXTRA_SUBJECT)?.takeIf { it.isNotBlank() && text?.contains(it) != true }
			return listOfNotNull(subject, text).joinToString("\n").ifEmpty { null }
		}
	}

	private val model get() = (application as NativeNoteApplication).model

	override fun onCreate(savedInstanceState: Bundle?) {
		super.onCreate(savedInstanceState)
		enableEdgeToEdge()
		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) setRecentsScreenshotEnabled(false)
		setContent {
			NativeNoteTheme {
				NativeNoteApp(model)
			}
		}
		if (savedInstanceState == null) handle(intent)
	}

	override fun onNewIntent(intent: Intent) {
		super.onNewIntent(intent)
		handle(intent)
	}

	private fun handle(intent: Intent) {
		when (intent.action) {
			ACTION_NEW_NOTE -> model.requestNote("")
			Intent.ACTION_SEND -> sharedText(intent)?.let(model::requestNote)
		}
	}

	override fun onStart() {
		super.onStart()
		model.appStarted()
	}

	override fun onStop() {
		super.onStop()
		if (!isChangingConfigurations) model.appStopped()
	}

	override fun onKeyShortcut(keyCode: Int, event: KeyEvent): Boolean {
		val shortcut = availableShortcuts().firstOrNull { it.keyCode == keyCode && event.hasModifiers(KeyEvent.META_CTRL_ON) }
			?: return super.onKeyShortcut(keyCode, event)
		shortcut.run(model)
		return true
	}

	override fun onProvideKeyboardShortcuts(data: MutableList<KeyboardShortcutGroup>, menu: Menu?, deviceId: Int) {
		super.onProvideKeyboardShortcuts(data, menu, deviceId)
		val shortcuts = availableShortcuts().map { KeyboardShortcutInfo(getString(it.label), it.keyCode, KeyEvent.META_CTRL_ON) }
		if (shortcuts.isNotEmpty()) data += KeyboardShortcutGroup(getString(R.string.app_name), shortcuts)
	}

	private fun availableShortcuts() = if (model.acceptsCommands) SHORTCUTS.filter { it.isAvailable(model) } else emptyList()
}

private class Shortcut(val keyCode: Int, val label: Int, val isAvailable: (AppModel) -> Boolean = { true }, val run: (AppModel) -> Unit)

private val SHORTCUTS = listOf(
	Shortcut(KeyEvent.KEYCODE_N, R.string.new_note) { it.createNote() },
	Shortcut(KeyEvent.KEYCODE_F, R.string.search) { it.requestSearch() },
	Shortcut(KeyEvent.KEYCODE_R, R.string.sync_now, isAvailable = { it.syncStatus.phase != SyncStatus.Phase.Off }) { it.syncNow() },
	Shortcut(KeyEvent.KEYCODE_L, R.string.lock) { it.lock() },
)
