package dev.hloth.nativenote

import android.view.KeyEvent
import android.view.KeyboardShortcutGroup
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTextInput
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import dev.hloth.nativenote.model.AppModel
import dev.hloth.nativenote.support.hasHint
import dev.hloth.nativenote.support.pressBack
import dev.hloth.nativenote.support.pressWithCtrl
import dev.hloth.nativenote.unlock.LibraryFiles
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class KeyboardShortcutsTest {
	@get:Rule
	val compose = createEmptyComposeRule()

	private val application = InstrumentationRegistry.getInstrumentation().targetContext.applicationContext as NativeNoteApplication
	private val model = application.model

	private fun text(id: Int) = application.getString(id)
	private fun field(id: Int) = compose.onNode(hasHint(text(id)))
	private fun press(id: Int) = compose.onNodeWithText(text(id)).assertIsEnabled().performSemanticsAction(SemanticsActions.OnClick)
	private fun focused(id: Int) = runCatching { field(id).fetchSemanticsNode().config[SemanticsProperties.Focused] }.getOrDefault(false)
	private fun waitFor(phase: AppModel.Phase) = compose.waitUntil(20_000) { model.phase == phase }

	private fun listed(scenario: ActivityScenario<MainActivity>): List<String> {
		val groups = mutableListOf<KeyboardShortcutGroup>()
		scenario.onActivity { it.onProvideKeyboardShortcuts(groups, null, -1) }
		return groups.flatMap { group -> group.items.map { it.label.toString() } }
	}

	@Test
	fun ctrlShortcutsCreateSearchAndLockOnlyInAnUnlockedLibrary() {
		LibraryFiles(application.noBackupFilesDir).erase()
		compose.waitUntil(5_000) { model.phase != AppModel.Phase.Loading }
		if (model.phase != AppModel.Phase.NeedsSetup) model.start()
		waitFor(AppModel.Phase.NeedsSetup)

		ActivityScenario.launch(MainActivity::class.java).use { scenario ->
			press(R.string.next)
			field(R.string.password).performTextInput("correct horse")
			field(R.string.confirm_password).performTextInput("correct horse")
			press(R.string.next)
			waitFor(AppModel.Phase.Unlocked)
			if (model.canUseBiometrics) press(R.string.not_now)
			compose.onNodeWithText(text(R.string.sync_offer_title)).assertIsDisplayed()
			assertEquals(emptyList<String>(), listed(scenario))
			pressWithCtrl(KeyEvent.KEYCODE_N)
			compose.waitForIdle()
			assertNull(model.selectedNote)
			press(R.string.not_now)
			compose.waitUntil(5_000) { !model.isOnboarding }
			assertEquals(listOf(R.string.new_note, R.string.search, R.string.lock).map(::text), listed(scenario))

			pressWithCtrl(KeyEvent.KEYCODE_N)
			compose.waitUntil(5_000) { model.selectedNote != null && focused(R.string.note) }
			val first = model.selectedNote!!.id
			pressWithCtrl(KeyEvent.KEYCODE_N)
			compose.waitUntil(5_000) { model.selectedNote?.id.let { it != null && it != first } }
			assertEquals("", model.selectedNote!!.body)

			pressWithCtrl(KeyEvent.KEYCODE_F)
			compose.waitUntil(5_000) { focused(R.string.search) }
			assertFalse(model.opensSearch)
			pressBack()
			compose.onNodeWithContentDescription(text(R.string.settings)).performClick()
			compose.onNodeWithText(text(R.string.export_notes)).assertIsDisplayed()
			pressWithCtrl(KeyEvent.KEYCODE_F)
			compose.waitUntil(5_000) { focused(R.string.search) }

			pressWithCtrl(KeyEvent.KEYCODE_L)
			waitFor(AppModel.Phase.Locked)
			assertEquals(emptyList<String>(), listed(scenario))
			pressWithCtrl(KeyEvent.KEYCODE_N)
			field(R.string.password).performTextInput("correct horse")
			press(R.string.unlock)
			waitFor(AppModel.Phase.Unlocked)
			compose.waitForIdle()
			assertNull(model.selectedNote)
		}
		LibraryFiles(application.noBackupFilesDir).erase()
	}
}
