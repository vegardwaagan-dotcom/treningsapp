package no.vegard.treningsapp

import android.app.Activity
import android.os.Bundle
import android.widget.ScrollView
import android.widget.TextView

/** Forklarer hva helsedataene brukes til. Health Connect krever at den finnes. */
class PrivacyActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val pad = (20 * resources.displayMetrics.density).toInt()
        setContentView(ScrollView(this).apply {
            fitsSystemWindows = true
            addView(TextView(context).apply {
                setPadding(pad, pad, pad, pad)
                textSize = 17f
                text = "Treningsappen viser helsedataene du velger, i fanen Helse og på Hjem.\n\n" +
                    "Dataene hentes fra Health Connect når du åpner appen. De lagres ikke i appen, " +
                    "tas ikke med i sikkerhetskopien og sendes aldri ut av telefonen.\n\n" +
                    "Slår du på deling, legger appen økter, mat, vann eller vekt i Health Connect, " +
                    "så andre apper du har gitt tilgang, kan hente dem.\n\n" +
                    "Du kan når som helst fjerne tilgangen i Health Connect."
            })
        })
    }
}
