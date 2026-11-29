package dev.hloth.nativenote.ui

import androidx.compose.foundation.indication
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.text.input.TextFieldState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.ripple
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import dev.hloth.nativenote.R
import dev.hloth.nativenote.model.AppModel
import dev.hloth.nativenote.model.Failure
import kotlin.time.Duration
import kotlinx.coroutines.launch

@Composable
fun SettingsScreen(
	onBack: () -> Unit,
	onChangePassword: suspend (String, String) -> Failure?,
	biometricUnlock: Boolean? = null,
	onEnableBiometrics: suspend (String) -> Failure? = { null },
	onDisableBiometrics: suspend () -> Failure? = { null },
	lockDelay: Duration? = null,
	onLockDelay: (Duration) -> Unit = {},
	exchange: @Composable () -> Unit = {},
	sync: @Composable () -> Unit = {},
	onLicenses: () -> Unit = {},
) {
	var changingPassword by rememberSaveable { mutableStateOf(false) }
	var enablingBiometrics by rememberSaveable { mutableStateOf(false) }
	var choosingLockDelay by rememberSaveable { mutableStateOf(false) }
	var failure by remember { mutableStateOf<Failure?>(null) }
	val scope = rememberCoroutineScope()
	val uriHandler = LocalUriHandler.current
	val context = LocalContext.current
	@Suppress("DEPRECATION")
	val version = remember(context) { context.packageManager.getPackageInfo(context.packageName, 0).versionName.orEmpty() }
	SubpageScaffold(stringResource(R.string.settings), onBack) { padding ->
		Column(Modifier.padding(padding).verticalScroll(rememberScrollState()).padding(bottom = 24.dp)) {
			SettingsSection(
				stringResource(R.string.settings_unlock),
				listOfNotNull(
					SettingsRow(stringResource(R.string.change_password), stringResource(R.string.password_subtitle), onClick = { changingPassword = true }),
					biometricUnlock?.let { on ->
						SettingsRow(
							stringResource(R.string.biometric_unlock),
							stringResource(R.string.biometric_unlock_explanation),
							checked = on,
							onClick = { if (on) scope.launch { failure = onDisableBiometrics() } else enablingBiometrics = true },
						)
					},
					lockDelay?.let { SettingsRow(stringResource(R.string.auto_lock), lockDelayLabel(it), onClick = { choosingLockDelay = true }) },
				),
			)
			sync()
			exchange()
			SettingsSection(
				stringResource(R.string.settings_about),
				listOf(
					SettingsRow(stringResource(R.string.help), onClick = {
						try {
							uriHandler.openUri(HELP)
						} catch (_: IllegalArgumentException) {
							failure = Failure.Unexpected(R.string.help_unopened, HELP)
						}
					}),
					SettingsRow(stringResource(R.string.third_party_licenses), onClick = onLicenses),
					SettingsRow(stringResource(R.string.version), version),
				),
			)
		}
	}
	if (changingPassword) ChangePasswordDialog(onDismiss = { changingPassword = false }, onChangePassword)
	if (enablingBiometrics) EnableBiometricsDialog(onDismiss = { enablingBiometrics = false }, onEnableBiometrics)
	if (choosingLockDelay && lockDelay != null) {
		LockDelayDialog(lockDelay, onDismiss = { choosingLockDelay = false }, onChoose = {
			choosingLockDelay = false
			onLockDelay(it)
		})
	}
	failure?.let { FailureDialog(it) { failure = null } }
}

@Composable
private fun LockDelayDialog(current: Duration, onDismiss: () -> Unit, onChoose: (Duration) -> Unit) {
	AlertDialog(
		onDismissRequest = onDismiss,
		modifier = Modifier.widthIn(max = maxDialogWidth()),
		title = { Text(stringResource(R.string.auto_lock)) },
		text = {
			DialogBody {
				Text(stringResource(R.string.auto_lock_explanation))
				Column(Modifier.selectableGroup()) {
					for (delay in AppModel.LOCK_DELAYS) {
						key(delay) {
							val press = remember { MutableInteractionSource() }
							Row(
								Modifier.fillMaxWidth().heightIn(min = 48.dp)
									.selectable(selected = delay == current, interactionSource = press, indication = null, role = Role.RadioButton, onClick = { onChoose(delay) }),
								verticalAlignment = Alignment.CenterVertically,
							) {
								RadioButton(selected = delay == current, onClick = null, Modifier.indication(press, ripple(bounded = false, radius = 20.dp)))
								Text(lockDelayLabel(delay), Modifier.padding(start = 16.dp))
							}
						}
					}
				}
			}
		},
		confirmButton = { TextButton(onClick = onDismiss) { Text(stringResource(R.string.cancel)) } },
	)
}

@Composable
private fun lockDelayLabel(delay: Duration): String =
	if (delay == Duration.ZERO) stringResource(R.string.auto_lock_immediately) else pluralStringResource(R.plurals.auto_lock_minutes, delay.inWholeMinutes.toInt(), delay.inWholeMinutes.toInt())

@Composable
private fun EnableBiometricsDialog(onDismiss: () -> Unit, onEnable: suspend (String) -> Failure?) {
	val password = remember { TextFieldState() }
	var working by remember { mutableStateOf(false) }
	var failure by remember { mutableStateOf<Failure?>(null) }
	val scope = rememberCoroutineScope()
	val canSubmit = password.text.isNotEmpty() && !working
	val submit = submit@{
		if (!canSubmit) return@submit
		working = true
		failure = null
		scope.launch {
			failure = onEnable(password.text.toString())
			working = false
			if (failure == null) onDismiss()
		}
	}
	AlertDialog(
		onDismissRequest = { if (!working) onDismiss() },
		modifier = Modifier.widthIn(max = maxDialogWidth()),
		title = { Text(stringResource(R.string.biometric_enable_prompt_title)) },
		text = {
			DialogBody {
				Text(stringResource(R.string.biometric_enable_explanation))
				PasswordField(
					password,
					stringResource(R.string.password),
					enabled = !working,
					error = failure?.let { failureMessage(it) },
					takesFocus = true,
					onEdit = { failure = null },
					onAction = submit,
				)
			}
		},
		confirmButton = {
			TextButton(onClick = submit, enabled = canSubmit) { BusyLabel(stringResource(R.string.turn_on), working) }
		},
		dismissButton = { TextButton(onClick = onDismiss, enabled = !working) { Text(stringResource(R.string.cancel)) } },
	)
}

@Composable
private fun ChangePasswordDialog(onDismiss: () -> Unit, onChangePassword: suspend (String, String) -> Failure?) {
	val current = remember { TextFieldState() }
	val new = remember { TextFieldState() }
	val verify = remember { TextFieldState() }
	var working by remember { mutableStateOf(false) }
	var mismatched by remember { mutableStateOf(false) }
	var failure by remember { mutableStateOf<Failure?>(null) }
	val scope = rememberCoroutineScope()
	val canSubmit = current.text.isNotEmpty() && new.text.isNotEmpty() && !working
	val submit = submit@{
		if (!canSubmit) return@submit
		mismatched = new.text.toString() != verify.text.toString()
		if (mismatched) return@submit
		working = true
		failure = null
		scope.launch {
			failure = onChangePassword(current.text.toString(), new.text.toString())
			working = false
			if (failure == null) onDismiss()
		}
	}
	AlertDialog(
		onDismissRequest = { if (!working) onDismiss() },
		modifier = Modifier.widthIn(max = maxDialogWidth()),
		title = { Text(stringResource(R.string.change_password)) },
		text = {
			DialogBody {
				Text(stringResource(R.string.change_password_explanation))
				PasswordField(
					current,
					stringResource(R.string.current_password),
					enabled = !working,
					error = failure?.let { failureMessage(it) },
					takesFocus = true,
					imeAction = ImeAction.Next,
					onEdit = { failure = null },
				)
				PasswordField(new, stringResource(R.string.new_password), enabled = !working, imeAction = ImeAction.Next, onEdit = { mismatched = false })
				PasswordField(
					verify,
					stringResource(R.string.verify_password),
					enabled = !working,
					error = if (mismatched) stringResource(R.string.new_passwords_mismatch) else null,
					onEdit = { mismatched = false },
					onAction = submit,
				)
			}
		},
		confirmButton = {
			TextButton(onClick = submit, enabled = canSubmit) {
				BusyLabel(stringResource(R.string.change_password), working)
			}
		},
		dismissButton = { TextButton(onClick = onDismiss, enabled = !working) { Text(stringResource(R.string.cancel)) } },
	)
}

private const val HELP = "https://git.hloth.dev/hloth/native-note/src/branch/main/docs/guides/getting-started.md"
