package com.quickremote.wear

import com.quickremote.wear.ui.notificationTipDue
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class NotificationTipTest {
    @Test
    fun saysOnceThatTheRemoteWillNotComeBack() {
        assertTrue(notificationTipDue(connected = true, asking = false, allowed = false, seen = false))
        assertFalse(notificationTipDue(connected = true, asking = false, allowed = false, seen = true))
    }

    @Test
    fun notWithThePermissionNorWhileItIsAskedForNorBeforeARemoteIsInUse() {
        assertFalse(notificationTipDue(connected = true, asking = false, allowed = true, seen = false))
        assertFalse(notificationTipDue(connected = true, asking = true, allowed = false, seen = false))
        assertFalse(notificationTipDue(connected = false, asking = false, allowed = false, seen = false))
    }
}
