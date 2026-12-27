package com.hightechentertainment.app.notifications

import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import com.hightechentertainment.app.AppNotificationHelper

class HteFirebaseMessagingService : FirebaseMessagingService() {
    override fun onNewToken(token: String) {
        super.onNewToken(token)
        FcmTokenRegistrar.register(applicationContext)
    }

    override fun onMessageReceived(message: RemoteMessage) {
        super.onMessageReceived(message)
        val title = message.data["title"] ?: message.notification?.title ?: "HTE Universe"
        val body = message.data["body"] ?: message.notification?.body ?: return
        AppNotificationHelper.show(
            context = applicationContext,
            title = title,
            message = body,
            notificationId = (message.messageId ?: body).hashCode()
        )
    }
}
