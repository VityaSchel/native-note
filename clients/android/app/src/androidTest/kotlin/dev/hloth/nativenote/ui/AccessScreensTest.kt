package dev.hloth.nativenote.ui

import android.view.View
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.height
import androidx.compose.material3.Button
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.input.InputMode
import androidx.compose.ui.input.InputModeManager
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.platform.LocalAutofillManager
import androidx.compose.ui.platform.LocalInputModeManager
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.UriHandler
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.DeviceConfigurationOverride
import androidx.compose.ui.test.FontScale
import androidx.compose.ui.test.ForcedSize
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.assertIsNotDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasProgressBarRangeInfo
import androidx.compose.ui.test.hasScrollAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.isFocused
import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performImeAction
import androidx.compose.ui.test.performKeyInput
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.pressKey
import androidx.compose.ui.test.requestFocus
import androidx.compose.ui.test.then
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import dev.hloth.nativenote.R
import dev.hloth.nativenote.model.Failure
import dev.hloth.nativenote.support.RecordingAutofillManager
import dev.hloth.nativenote.support.WithoutKeyboard
import dev.hloth.nativenote.support.appModel
import dev.hloth.nativenote.support.await
import dev.hloth.nativenote.support.hasHint
import dev.hloth.nativenote.support.pressBack
import kotlin.time.Duration
import kotlin.time.Duration.Companion.minutes
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class AccessScreensTest {
	@get:Rule
	val folder = TemporaryFolder()

	@get:Rule
	val compose = createComposeRule()

	private fun text(id: Int) = InstrumentationRegistry.getInstrumentation().targetContext.getString(id)

	private fun node(id: Int) = compose.onNodeWithText(text(id))
	private fun field(id: Int) = compose.onNode(hasHint(text(id)))

	private fun dialogButton(id: Int) = compose.onNode(hasText(text(id)) and hasClickAction() and hasAnyAncestor(isDialog()))

	private fun setContent(content: @Composable () -> Unit) = compose.setContent { WithoutKeyboard(content) }

	@Test
	fun onboardingWelcomesThenRefusesMismatchedPasswords() {
		val submitted = mutableListOf<String>()
		setContent { OnboardingScreen(hasSecureHardware = true, isWorking = false, onSetUp = { submitted += it }) }

		node(R.string.welcome_title).assertIsDisplayed()
		node(R.string.next).performClick()
		node(R.string.password_title).assertIsDisplayed()
		node(R.string.next).assertIsNotEnabled()

		field(R.string.password).performTextInput("correct horse")
		field(R.string.confirm_password).performTextInput("correct hose")
		node(R.string.next).performClick()

		node(R.string.passwords_mismatch).assertIsDisplayed()
		assertEquals(emptyList<String>(), submitted)
	}

	@Test
	fun onboardingSubmitsWhenBothPasswordsMatch() {
		val submitted = mutableListOf<String>()
		setContent { OnboardingScreen(hasSecureHardware = true, isWorking = false, onSetUp = { submitted += it }) }
		node(R.string.next).performClick()

		field(R.string.password).performTextInput("correct horse")
		field(R.string.confirm_password).performTextInput("correct horse")
		node(R.string.next).assertIsEnabled().performClick()

		assertEquals(listOf("correct horse"), submitted)
	}

	@Test
	fun onboardingWarnsWithoutSecureHardware() {
		setContent { OnboardingScreen(hasSecureHardware = false, isWorking = false, onSetUp = {}) }
		node(R.string.next).performClick()

		node(R.string.no_secure_hardware).assertIsDisplayed()
	}

	@Test
	fun unlockSubmitsThePasswordAndReportsAWrongOne() {
		val submitted = mutableListOf<String>()
		var wrong by mutableStateOf(false)
		setContent { UnlockScreen(wrongPassword = wrong, isWorking = false, onUnlock = { submitted += it }, onErase = {}) }

		node(R.string.unlock).assertIsNotEnabled()
		field(R.string.password).performTextInput("guess")
		node(R.string.unlock).performClick()
		assertEquals(listOf("guess"), submitted)

		wrong = true
		node(R.string.wrong_password).assertIsDisplayed()
	}

	@Test
	fun forgettingThePasswordErasesOnlyAfterConfirming() {
		var erased = 0
		setContent { UnlockScreen(wrongPassword = false, isWorking = false, onUnlock = {}, onErase = { erased++ }) }

		node(R.string.forgot_password).performClick()
		node(R.string.erase_title).assertIsDisplayed()
		dialogButton(R.string.cancel).performClick()
		assertEquals(0, erased)

		node(R.string.forgot_password).performClick()
		dialogButton(R.string.erase_action).performClick()
		assertEquals(1, erased)
	}

	@Test
	fun changingThePasswordChecksTheNewOneTwiceAndShowsAFailure() {
		val attempts = mutableListOf<Pair<String, String>>()
		var answer: Failure? = Failure.WrongPassword
		setContent {
			SettingsScreen(onBack = {}, onChangePassword = { current, new ->
				attempts += current to new
				answer
			})
		}
		node(R.string.change_password).performClick()

		field(R.string.current_password).performTextInput("old")
		field(R.string.new_password).performTextInput("new one")
		field(R.string.verify_password).performTextInput("new on")
		dialogButton(R.string.change_password).performClick()
		node(R.string.new_passwords_mismatch).assertIsDisplayed()
		assertEquals(emptyList<Pair<String, String>>(), attempts)

		field(R.string.verify_password).performTextInput("e")
		dialogButton(R.string.change_password).performClick()
		node(R.string.wrong_password).assertIsDisplayed()
		field(R.string.current_password).assertIsFocused()
		assertEquals(listOf("old" to "new one"), attempts)

		answer = null
		dialogButton(R.string.change_password).performClick()
		node(R.string.change_password_explanation).assertDoesNotExist()
	}

	@Test
	fun aFilledPasswordFieldKeepsItsNameAsAHintThatDoesNotReplaceItsValue() {
		setContent { UnlockScreen(wrongPassword = false, isWorking = false, onUnlock = {}, onErase = {}) }

		field(R.string.password).performTextInput("typed")

		val semantics = field(R.string.password).fetchSemanticsNode().config
		assertFalse(SemanticsProperties.ContentDescription in semantics)
	}

	@Test
	fun settingsOpensTheThirdPartyLicenses() {
		var opened = false
		setContent { SettingsScreen(onBack = {}, onChangePassword = { _, _ -> null }, onLicenses = { opened = true }) }

		node(R.string.third_party_licenses).performClick()

		assertTrue(opened)
	}

	@Test
	fun theLicensesScreenShowsEveryNoticeThroughTheApacheTermsAndGoesBack() {
		var closed = false
		setContent { LicensesScreen(onBack = { closed = true }) }

		compose.onNodeWithText("SQLCipher").assertIsDisplayed()
		compose.onNode(hasScrollAction()).performScrollToNode(hasText("END OF TERMS AND CONDITIONS"))
		compose.onNodeWithText("END OF TERMS AND CONDITIONS").assertIsDisplayed()
		compose.onNodeWithContentDescription(text(R.string.back)).performClick()

		assertTrue(closed)
	}

	@Test
	fun anEmptyFieldIsNamedOnce() {
		setContent { UnlockScreen(wrongPassword = false, isWorking = false, onUnlock = {}, onErase = {}) }

		assertFalse(SemanticsProperties.Text in field(R.string.password).fetchSemanticsNode().config)
	}

	@Test
	fun aFieldsErrorIsItsMessage() {
		setContent { UnlockScreen(wrongPassword = true, isWorking = false, onUnlock = {}, onErase = {}) }

		assertEquals(text(R.string.wrong_password), field(R.string.password).fetchSemanticsNode().config[SemanticsProperties.Error])
	}

	@Test
	fun aMismatchGoesAwayWhenTheFieldIsEditedAndComesBackWhenRepeated() {
		setContent { OnboardingScreen(hasSecureHardware = true, isWorking = false, onSetUp = {}) }
		node(R.string.next).performClick()
		field(R.string.password).performTextInput("correct horse")
		field(R.string.confirm_password).performTextInput("correct")
		node(R.string.next).performClick()
		node(R.string.passwords_mismatch).assertIsDisplayed()
		field(R.string.confirm_password).assertIsFocused()

		field(R.string.confirm_password).performTextInput(" h")
		node(R.string.passwords_mismatch).assertDoesNotExist()
		node(R.string.next).performClick()
		node(R.string.passwords_mismatch).assertIsDisplayed()
	}

	@Test
	fun theNextKeyMovesToTheNextField() {
		setContent { OnboardingScreen(hasSecureHardware = true, isWorking = false, onSetUp = {}) }
		node(R.string.next).performClick()

		field(R.string.password).performTextInput("correct horse")
		field(R.string.password).performImeAction()

		field(R.string.confirm_password).assertIsFocused()
	}

	@Test
	fun backOnThePasswordStepReturnsToWelcome() {
		setContent { OnboardingScreen(hasSecureHardware = true, isWorking = false, onSetUp = {}) }
		node(R.string.next).performClick()
		node(R.string.password_title).assertIsDisplayed()

		pressBack()

		node(R.string.welcome_title).assertIsDisplayed()
	}

	@Test
	fun cancelingTheBiometricPromptStaysOnTheOffer() {
		var finished = false
		var offers by mutableStateOf(false)
		setContent {
			OnboardingScreen(hasSecureHardware = true, isWorking = false, onSetUp = { offers = true }, offersBiometrics = offers, isBiometricUnlockOn = { false }, onFinish = { finished = true })
		}
		setPassword()

		node(R.string.set_up_biometric_unlock).performClick()
		compose.waitForIdle()

		assertFalse(finished)
		node(R.string.biometric_offer_title).assertIsDisplayed()
		assertEquals(LiveRegionMode.Assertive, node(R.string.biometric_not_set_up).fetchSemanticsNode().config[SemanticsProperties.LiveRegion])
	}

	@Test
	fun theBiometricOfferAsksForThePasswordOnceTheTypedOneIsGone() {
		var enabledWith: String? = null
		var finished = false
		setContent {
			OnboardingScreen(
				hasSecureHardware = true,
				isWorking = false,
				onSetUp = {},
				offersBiometrics = true,
				onEnableBiometrics = {
					enabledWith = it
					null
				},
				onFinish = { finished = true },
			)
		}

		node(R.string.set_up_biometric_unlock).assertIsNotEnabled()
		assertFalse(finished)
		field(R.string.password).performTextInput("correct horse")
		node(R.string.set_up_biometric_unlock).performClick()

		compose.waitUntil(5_000) { finished }
		assertEquals("correct horse", enabledWith)
	}

	@Test
	fun theBiometricOfferStaysUntilItIsAnswered() {
		var available by mutableStateOf(true)
		val model = appModel(folder.root, biometricsAvailable = { available })
		model.await { start() }
		model.await { setUp("correct horse") }
		setContent { NativeNoteTheme { NativeNoteApp(model) } }
		node(R.string.biometric_offer_title).assertIsDisplayed()

		available = false
		compose.waitForIdle()
		node(R.string.biometric_offer_title).assertIsDisplayed()

		node(R.string.not_now).performClick()
		node(R.string.sync_offer_title).assertIsDisplayed()
	}

	@Test
	fun typingAPasswordNeverLeavesAnythingToSave() {
		val autofill = RecordingAutofillManager()
		setContent {
			CompositionLocalProvider(LocalAutofillManager provides autofill) {
				OnboardingScreen(hasSecureHardware = true, isWorking = false, onSetUp = {})
			}
		}
		node(R.string.next).performClick()

		for (id in listOf(R.string.password, R.string.confirm_password)) {
			val before = autofill.cancels
			field(id).performTextInput("correct horse")
			compose.waitForIdle()
			assertTrue(autofill.cancels > before)
		}
		assertEquals(0, autofill.commits)
	}

	private fun setPassword() {
		node(R.string.next).performClick()
		field(R.string.password).performTextInput("correct horse")
		field(R.string.confirm_password).performTextInput("correct horse")
		node(R.string.next).performClick()
	}

	@Test
	fun aboutOffersHelpAndTheVersion() {
		val opened = mutableListOf<String>()
		val handler = object : UriHandler {
			override fun openUri(uri: String) {
				opened += uri
			}
		}
		val context = InstrumentationRegistry.getInstrumentation().targetContext
		@Suppress("DEPRECATION")
		val version = context.packageManager.getPackageInfo(context.packageName, 0).versionName!!
		setContent { CompositionLocalProvider(LocalUriHandler provides handler) { SettingsScreen(onBack = {}, onChangePassword = { _, _ -> null }) } }

		compose.onNodeWithText(version).performScrollTo().assertIsDisplayed()
		node(R.string.help).performScrollTo().performClick()

		assertEquals(listOf("https://git.hloth.dev/hloth/native-note/src/branch/main/docs/guides/getting-started.md"), opened)
	}

	@Test
	fun helpWithoutABrowserGivesTheAddressInstead() {
		val handler = object : UriHandler {
			override fun openUri(uri: String) = throw IllegalArgumentException("Can't open $uri.")
		}
		setContent { CompositionLocalProvider(LocalUriHandler provides handler) { SettingsScreen(onBack = {}, onChangePassword = { _, _ -> null }) } }

		node(R.string.help).performScrollTo().performClick()

		compose.onNode(hasText("https://git.hloth.dev/hloth/native-note/src/branch/main/docs/guides/getting-started.md", substring = true) and hasAnyAncestor(isDialog())).assertIsDisplayed()
	}

	@Test
	fun autoLockOffersTheDelaysAndSaysTheChosenOne() {
		var chosen: Duration? = null
		var delay by mutableStateOf(1.minutes)
		setContent {
			SettingsScreen(onBack = {}, onChangePassword = { _, _ -> null }, lockDelay = delay, onLockDelay = {
				chosen = it
				delay = it
			})
		}
		val context = InstrumentationRegistry.getInstrumentation().targetContext
		val fiveMinutes = context.resources.getQuantityString(R.plurals.auto_lock_minutes, 5, 5)

		compose.onNodeWithText(context.resources.getQuantityString(R.plurals.auto_lock_minutes, 1, 1)).assertIsDisplayed()
		node(R.string.auto_lock).performClick()
		assertEquals(3, compose.onAllNodes(hasAnyAncestor(isDialog()) and SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.RadioButton)).fetchSemanticsNodes().size)
		val option = compose.onNode(hasText(fiveMinutes) and hasAnyAncestor(isDialog()))
		assertEquals(Role.RadioButton, option.fetchSemanticsNode().config[SemanticsProperties.Role])
		option.performClick()

		assertEquals(5.minutes, chosen)
		compose.onNode(isDialog()).assertDoesNotExist()
		compose.onNodeWithText(fiveMinutes).assertIsDisplayed()
	}

	@Test
	fun theBiometricRowSaysWhetherItIsOn() {
		setContent { SettingsScreen(onBack = {}, onChangePassword = { _, _ -> null }, biometricUnlock = true) }

		node(R.string.biometric_unlock).assertIsOn()
		assertEquals(Role.Switch, node(R.string.biometric_unlock).fetchSemanticsNode().config[SemanticsProperties.Role])
	}

	@Test
	fun everyScreenHasAPaneTitleAndHeadings() {
		var shown by mutableStateOf<@Composable () -> Unit>({})
		setContent { shown() }
		val screens = listOf<@Composable () -> Unit>(
			{ OnboardingScreen(hasSecureHardware = true, isWorking = false, onSetUp = {}) },
			{ UnlockScreen(wrongPassword = false, isWorking = false, onUnlock = {}, onErase = {}) },
			{ SettingsScreen(onBack = {}, onChangePassword = { _, _ -> null }) },
			{ LicensesScreen(onBack = {}) },
		)
		for (screen in screens) {
			shown = screen
			compose.waitForIdle()
			assertEquals(1, compose.onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.PaneTitle)).fetchSemanticsNodes().size)
			assertTrue(compose.onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.Heading)).fetchSemanticsNodes().isNotEmpty())
		}
	}

	@Test
	fun aBusyButtonKeepsItsNameAndItsSpinnerIsSilent() {
		setContent {
			host = LocalView.current
			UnlockScreen(wrongPassword = false, isWorking = true, onUnlock = {}, onErase = {})
		}

		assertEquals(text(R.string.busy), node(R.string.unlock).fetchSemanticsNode().config[SemanticsProperties.StateDescription])
		compose.onNode(hasProgressBarRangeInfo(ProgressBarRangeInfo.Indeterminate), useUnmergedTree = true).assertDoesNotExist()
		val label = compose.onNodeWithText(text(R.string.unlock), useUnmergedTree = true).fetchSemanticsNode()
		val info = compose.runOnIdle { host!!.accessibilityNodeProvider.createAccessibilityNodeInfo(label.id)!! }
		assertTrue(info.isVisibleToUser)
	}

	@Test
	fun theActionKeepsItsFocusWhenTheKeyboardTakesTheRoom() {
		var height by mutableStateOf(500.dp)
		val focus = FocusRequester()
		setContent {
			inputMode = LocalInputModeManager.current
			Box(Modifier.height(height)) {
				FormPage(pane = "Pane", title = "Title", icon = R.drawable.ic_lock, actions = { Button(onClick = {}, Modifier.focusRequester(focus)) { Text("Action") } }) {
					Button(onClick = {}) { Text("First") }
				}
			}
		}
		compose.runOnIdle {
			inputMode!!.requestInputMode(InputMode.Keyboard)
			focus.requestFocus()
		}
		compose.onNodeWithText("Action").assertIsFocused()

		for (next in listOf(250.dp, 500.dp)) {
			height = next
			compose.onNodeWithText("Action").assertIsFocused()
		}
	}

	@Test
	fun theLicensesScrollWithAKeyboardAlone() {
		setContent {
			inputMode = LocalInputModeManager.current
			LicensesScreen(onBack = {})
		}
		compose.runOnIdle { inputMode!!.requestInputMode(InputMode.Keyboard) }
		compose.onNodeWithContentDescription(text(R.string.back)).requestFocus()
		compose.onNodeWithText("SQLCipher").assertIsDisplayed()

		repeat(12) { compose.onNode(isFocused()).performKeyInput { pressKey(Key.Tab) } }
		compose.onNode(isFocused()).performKeyInput { pressKey(Key.PageDown) }
		compose.waitForIdle()

		compose.onNodeWithText("SQLCipher").assertIsNotDisplayed()
	}

	private var host: View? = null
	private var inputMode: InputModeManager? = null

	@Test
	fun atTheLargestTextOnANarrowPhoneTheUnlockButtonKeepsItsLabelOnOneLine() {
		setContent {
			DeviceConfigurationOverride(DeviceConfigurationOverride.FontScale(2f) then DeviceConfigurationOverride.ForcedSize(DpSize(320.dp, 640.dp))) {
				UnlockScreen(wrongPassword = false, isWorking = false, onUnlock = {}, onErase = {})
			}
		}

		val layouts = mutableListOf<TextLayoutResult>()
		compose.onNodeWithText(text(R.string.unlock), useUnmergedTree = true).performSemanticsAction(SemanticsActions.GetTextLayoutResult) { it(layouts) }
		val label = layouts.single()
		assertEquals(1, label.lineCount)
		assertTrue(label.getLineRight(0) - label.getLineLeft(0) <= label.size.width + 1)
		assertTrue(label.getLineBottom(0) <= label.size.height + 1)
	}
}
