// This small JVM runner uses the Android project's actual serializers and billing functions.
// It never builds, signs or installs an APK or touches an Android database.
import com.subnook.app.data.*
import com.subnook.app.domain.Billing
import kotlinx.serialization.json.Json
import java.io.File
import java.time.LocalDate
import java.util.Base64
import java.util.Locale
import javax.imageio.ImageIO

fun main(args: Array<String>) {
    Locale.setDefault(Locale.US)
    val dir = File(args[0])
    val json = Json { prettyPrint = true; ignoreUnknownKeys = true; encodeDefaults = true }
    val input = File(dir,"from-harmony.json").readText()
    val state = json.decodeFromString(BackupFile.serializer(), input)
    check(state.app == "Subnook" && state.version == 1)
    check(state.subscriptions.size == 248)
    check(state.payments.size == 1 && state.payments.single().subscriptionId == 23L)
    for (data in state.icons.values) {
        val image = ImageIO.read(Base64.getDecoder().decode(data).inputStream())
        check(image != null && image.width == 1 && image.height == 1)
    }
    File(dir,"from-kotlin.json").writeText(json.encodeToString(BackupFile.serializer(),state))
    val base = state.subscriptions.first()
    val rates = RateTable(Currencies.fallbackRates,0)
    val rng = java.util.Random(8217L)
    File(dir,"reference.tsv").printWriter().use { out ->
        repeat(1200) { n ->
            val year = 1970+rng.nextInt(140)
            val month = 1+rng.nextInt(12)
            val anchor = 1+rng.nextInt(31)
            val first = LocalDate.of(year,month,1)
            val due = first.withDayOfMonth(minOf(anchor,first.lengthOfMonth()))
            val from = due.plusDays(rng.nextInt(1500).toLong()-40)
            val to = from.plusDays(rng.nextInt(520).toLong())
            val unit = CycleUnit.entries[n%4]
            val count = 1 + rng.nextInt(12)
            val currency = Currencies.list[n%Currencies.list.size].code
            val s = base.copy(nextBillingDay=due.toEpochDay(),anchorDay=anchor,cycleUnit=unit,
              currency=currency,cycleCount=count,amount=(rng.nextInt(250000)+1)/100.0)
            val events = Billing.upcoming(s,from,to).joinToString(",") { it.toEpochDay().toString() }
            val monthly = Billing.periodCost(s,SummaryPeriod.MONTH)
            val converted = rates.convert(monthly,currency,"CNY")
            out.println(listOf(due.toEpochDay(),anchor,unit.name,count,s.amount,currency,from.toEpochDay(),
              to.toEpochDay(),Billing.next(s).toEpochDay(),monthly,converted,Currencies.formatList(s.amount,currency),events).joinToString("\t"))
        }
    }
    println("Kotlin decoded 248 subscriptions, one payment, one PNG, and wrote 1200 reference cases.")
}
