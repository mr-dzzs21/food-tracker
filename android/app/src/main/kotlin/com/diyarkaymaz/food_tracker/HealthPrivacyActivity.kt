package com.diyarkaymaz.food_tracker

import android.app.Activity
import android.os.Bundle
import android.widget.TextView
import android.text.util.Linkify
import java.util.Locale

class HealthPrivacyActivity : Activity() {
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        val de = Locale.getDefault().language == "de"
        val policy = if (de) "datenschutz" else "privacy"
        val body = if (de)
            "Mealtrack liest auf Wunsch Gewicht, Schritte und aktive Energie für die Tagesansicht. Die Werte werden nur angezeigt, weder gespeichert noch an die KI gesendet. Den Zugriff kannst du in Health Connect widerrufen."
        else
            "On request, Mealtrack reads weight, steps and active energy for today's summary. Values are displayed only, never stored or sent to AI. Revoke access in Health Connect."
        setContentView(TextView(this).apply {
            val p = (24 * resources.displayMetrics.density).toInt()
            setPadding(p, p, p, p)
            textSize = 18f
            autoLinkMask = Linkify.WEB_URLS
            text = "$body\n\nhttps://mr-dzzs21.github.io/food-tracker/$policy.html"
        })
    }
}
