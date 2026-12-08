package io.github.sergeyfilin.floplaylists

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // When the activity is relaunched from Recents, Android redelivers the
        // original SEND/VIEW intent. receive_sharing_intent reads activity.intent
        // in onAttachedToActivity (during super.onCreate) and would treat it as a
        // fresh share, so swap it for a plain launcher intent first.
        val current = intent
        if (current != null &&
            (current.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0 &&
            current.action in REDELIVERED_ACTIONS
        ) {
            intent = Intent(Intent.ACTION_MAIN).apply {
                addCategory(Intent.CATEGORY_LAUNCHER)
                setPackage(packageName)
            }
        }
        super.onCreate(savedInstanceState)
    }

    private companion object {
        val REDELIVERED_ACTIONS = setOf(
            Intent.ACTION_SEND,
            Intent.ACTION_SEND_MULTIPLE,
            Intent.ACTION_VIEW,
        )
    }
}
