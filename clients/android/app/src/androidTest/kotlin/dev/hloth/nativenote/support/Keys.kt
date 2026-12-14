package dev.hloth.nativenote.support

import android.os.SystemClock
import android.view.KeyEvent
import androidx.test.platform.app.InstrumentationRegistry

fun pressBack() = InstrumentationRegistry.getInstrumentation().sendKeyDownUpSync(KeyEvent.KEYCODE_BACK)

fun pressWithCtrl(keyCode: Int) {
	val time = SystemClock.uptimeMillis()
	val ctrl = KeyEvent.META_CTRL_ON or KeyEvent.META_CTRL_LEFT_ON
	for (action in listOf(KeyEvent.ACTION_DOWN, KeyEvent.ACTION_UP)) InstrumentationRegistry.getInstrumentation().sendKeySync(KeyEvent(time, time, action, keyCode, 0, ctrl))
}
