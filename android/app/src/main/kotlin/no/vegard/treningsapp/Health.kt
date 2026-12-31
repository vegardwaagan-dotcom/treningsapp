package no.vegard.treningsapp

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.util.Log
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.HealthConnectFeatures
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.aggregate.AggregateMetric
import androidx.health.connect.client.aggregate.AggregationResult
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.*
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.request.AggregateGroupByPeriodRequest
import androidx.health.connect.client.request.AggregateRequest
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import androidx.health.connect.client.units.Energy
import androidx.health.connect.client.units.Mass
import androidx.health.connect.client.units.Percentage
import androidx.health.connect.client.units.Volume
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.time.Instant
import java.time.LocalDateTime
import java.time.Period
import java.time.ZoneId
import kotlin.reflect.KClass
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Leser fra og skriver til Health Connect, som Samsung Health synkroniserer med. */
class Health(private val activity: Activity) {
    companion object {
        const val ASK = 8
        private const val HISTORY = HealthPermission.PERMISSION_READ_HEALTH_DATA_HISTORY
        private const val PROVIDER = "com.google.android.apps.healthdata"

        /** Mer enn dette per funksjon gir ingen bedre graf. */
        private const val MAX = 20000
    }

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private val client by lazy { HealthConnectClient.getOrCreate(activity) }
    private var reply: MethodChannel.Result? = null

    /** Navnene er de samme som HealthKind i lib/health.dart. */
    private val types: Map<String, KClass<out Record>> by lazy {
        mapOf(
            "steps" to StepsRecord::class,
            "distance" to DistanceRecord::class,
            "active" to ActiveCaloriesBurnedRecord::class,
            "total" to TotalCaloriesBurnedRecord::class,
            "floors" to FloorsClimbedRecord::class,
            "exercise" to ExerciseSessionRecord::class,
            "vo2" to Vo2MaxRecord::class,
            "speed" to SpeedRecord::class,
            "power" to PowerRecord::class,
            "sleep" to SleepSessionRecord::class,
            "heart" to HeartRateRecord::class,
            "resting" to RestingHeartRateRecord::class,
            "hrv" to HeartRateVariabilityRmssdRecord::class,
            "oxygen" to OxygenSaturationRecord::class,
            "pressure" to BloodPressureRecord::class,
            "breath" to RespiratoryRateRecord::class,
            "weight" to WeightRecord::class,
            "fat" to BodyFatRecord::class,
            "lean" to LeanBodyMassRecord::class,
            "bone" to BoneMassRecord::class,
            "bodyWater" to BodyWaterMassRecord::class,
            "bmr" to BasalMetabolicRateRecord::class,
            "height" to HeightRecord::class,
            "temperature" to BodyTemperatureRecord::class,
            "glucose" to BloodGlucoseRecord::class,
            "food" to NutritionRecord::class,
            "water" to HydrationRecord::class,
            "cycle" to MenstruationPeriodRecord::class)
    }

    /** Navnene er de samme som HealthShare i lib/health.dart. */
    private val shares: Map<String, List<KClass<out Record>>> by lazy {
        mapOf(
            "workouts" to listOf(ExerciseSessionRecord::class),
            "diary" to listOf(NutritionRecord::class),
            "drink" to listOf(HydrationRecord::class),
            "scale" to listOf(WeightRecord::class, BodyFatRecord::class))
    }

    private fun status(): String {
        if (Build.VERSION.SDK_INT < 28) return "none"
        return when (HealthConnectClient.getSdkStatus(activity)) {
            HealthConnectClient.SDK_AVAILABLE -> "ok"
            HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED -> "install"
            else -> "none"
        }
    }

    fun close() = scope.cancel()

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> result.success(status())
            "granted" -> run(result) { granted() }
            "ask" -> run(result) {
                ask(call.argument<List<String>>("read")!!, call.argument<List<String>>("write")!!)
                reply?.success(false)
                reply = result
                KEEP
            }
            "read" -> run(result) {
                read(call.argument<List<String>>("types")!!,
                    call.argument<Number>("from")!!.toLong(), call.argument<Number>("to")!!.toLong())
            }
            "session" -> run(result) {
                session(call.argument<Number>("start")!!.toLong(), call.argument<Number>("end")!!.toLong())
            }
            "write" -> run(result) {
                write(call.argument<List<Map<String, Any?>>>("upsert")!!,
                    call.argument<List<Map<String, Any?>>>("delete")!!)
                null
            }
            "open" -> { open(call.arguments == true); result.success(null) }
            else -> result.notImplemented()
        }
    }

    /** Svaret kommer senere, fra [asked]. */
    private object KEEP

    private fun run(result: MethodChannel.Result, work: suspend () -> Any?) {
        if (status() != "ok") return result.error("status", status(), null)
        scope.launch {
            try {
                val r = work()
                if (r !== KEEP) result.success(r)
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                Log.w("Health", e)
                result.error(e.javaClass.simpleName, e.message, null)
            }
        }
    }

    // ---- Tilgang ----

    private suspend fun permissions() = client.permissionController.getGrantedPermissions()

    private fun readPermission(id: String) = HealthPermission.getReadPermission(types.getValue(id))
    private fun writePermissions(id: String) =
        shares.getValue(id).map { HealthPermission.getWritePermission(it) }

    private suspend fun granted(): Map<String, Any> {
        val g = permissions()
        return mapOf(
            "read" to types.keys.filter { readPermission(it) in g },
            "write" to shares.keys.filter { g.containsAll(writePermissions(it)) })
    }

    private suspend fun ask(read: List<String>, write: List<String>) {
        val want = (read.map(::readPermission) + write.flatMap(::writePermissions)).toMutableSet()
        // Uten denne gir Health Connect bare de siste 30 dagene før tilgangen ble gitt.
        if (read.isNotEmpty() && client.features.getFeatureStatus(
                HealthConnectFeatures.FEATURE_READ_HEALTH_DATA_HISTORY) ==
            HealthConnectFeatures.FEATURE_STATUS_AVAILABLE) want += HISTORY
        want -= permissions()
        if (Build.VERSION.SDK_INT >= 34) activity.requestPermissions(want.toTypedArray(), ASK)
        else @Suppress("DEPRECATION") activity.startActivityForResult(
            PermissionController.createRequestPermissionResultContract().createIntent(activity, want), ASK)
    }

    fun asked() {
        reply?.success(true)
        reply = null
    }

    /** Åpner tilgangene for appen, eller Play Butikk når Health Connect mangler. */
    private fun open(install: Boolean) {
        val tries = if (install) listOf(
            Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=$PROVIDER")),
            Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/details?id=$PROVIDER")))
        else listOfNotNull(
            if (Build.VERSION.SDK_INT < 34) null
            else Intent("android.health.connect.action.MANAGE_HEALTH_PERMISSIONS")
                .putExtra(Intent.EXTRA_PACKAGE_NAME, activity.packageName),
            Intent(HealthConnectClient.ACTION_HEALTH_CONNECT_SETTINGS))
        for (i in tries) if (runCatching { activity.startActivity(i) }.isSuccess) return
    }

    // ---- Lesing ----

    private fun row(t: Instant, vararg v: Double?) = mapOf("t" to t.toEpochMilli(), "v" to v.toList())

    private suspend fun read(ids: List<String>, from: Long, to: Long): Map<String, Any> {
        val ok = permissions()
        val data = mutableMapOf<String, Any>()
        val failed = mutableListOf<String>()
        val a = Instant.ofEpochMilli(from)
        val b = Instant.ofEpochMilli(to)
        withContext(Dispatchers.IO) {
            for (id in ids) {
                if (id !in types || readPermission(id) !in ok) continue
                try {
                    data[id] = one(id, a, b)
                } catch (e: CancellationException) {
                    throw e
                } catch (e: Exception) {
                    Log.w("Health", id, e)
                    failed += id
                }
            }
        }
        return mapOf("data" to data, "failed" to failed)
    }

    /** Summer og snitt per døgn. Health Connect fjerner dobbeltføring mellom apper. */
    private suspend fun daily(
        a: Instant, b: Instant, vararg metrics: AggregateMetric<*>,
        value: (AggregationResult) -> List<Double?>): List<Any> {
        val zone = ZoneId.systemDefault()
        val start = LocalDateTime.ofInstant(a, zone).toLocalDate().atStartOfDay()
        return client.aggregateGroupByPeriod(AggregateGroupByPeriodRequest(
            metrics.toSet(), TimeRangeFilter.between(start, LocalDateTime.ofInstant(b, zone)),
            Period.ofDays(1)))
            .mapNotNull {
                val v = value(it.result)
                if (v.firstOrNull() == null) null
                else row(it.startTime.atZone(zone).toInstant(), *v.toTypedArray())
            }
    }

    /**
     * Health Connect summerer bare apper som står på prioriteringslista. Er
     * summen tom, regnes den ut fra målingene, fra appen med mest per døgn.
     */
    private suspend inline fun <reified T : Record> List<Any>.orRaw(
        a: Instant, b: Instant, time: (T) -> Instant, value: (T) -> Double): List<Any> {
        if (isNotEmpty()) return this
        val zone = ZoneId.systemDefault()
        return all<T>(a, b).groupBy { time(it).atZone(zone).toLocalDate() }.map { (day, list) ->
            row(day.atStartOfDay(zone).toInstant(),
                list.groupBy { it.metadata.dataOrigin.packageName }.values
                    .maxOf { l -> l.sumOf { value(it) } })
        }
    }

    private suspend inline fun <reified T : Record> all(a: Instant, b: Instant): List<T> {
        val out = mutableListOf<T>()
        var page: String? = null
        do {
            val r = client.readRecords(ReadRecordsRequest(
                T::class, TimeRangeFilter.between(a, b),
                ascendingOrder = false, pageSize = 1000, pageToken = page))
            out += r.records
            page = r.pageToken
        } while (page != null && out.size < MAX)
        return out.asReversed()
    }

    private suspend fun one(id: String, a: Instant, b: Instant): List<Any> = when (id) {
        "steps" -> daily(a, b, StepsRecord.COUNT_TOTAL) {
            listOf(it[StepsRecord.COUNT_TOTAL]?.toDouble()) }
            .orRaw<StepsRecord>(a, b, { it.startTime }) { it.count.toDouble() }
        "distance" -> daily(a, b, DistanceRecord.DISTANCE_TOTAL) {
            listOf(it[DistanceRecord.DISTANCE_TOTAL]?.inKilometers) }
            .orRaw<DistanceRecord>(a, b, { it.startTime }) { it.distance.inKilometers }
        "active" -> daily(a, b, ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL) {
            listOf(it[ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL]?.inKilocalories) }
            .orRaw<ActiveCaloriesBurnedRecord>(a, b, { it.startTime }) { it.energy.inKilocalories }
        "total" -> daily(a, b, TotalCaloriesBurnedRecord.ENERGY_TOTAL) {
            listOf(it[TotalCaloriesBurnedRecord.ENERGY_TOTAL]?.inKilocalories) }
        "floors" -> daily(a, b, FloorsClimbedRecord.FLOORS_CLIMBED_TOTAL) {
            listOf(it[FloorsClimbedRecord.FLOORS_CLIMBED_TOTAL]) }
            .orRaw<FloorsClimbedRecord>(a, b, { it.startTime }) { it.floors }
        "water" -> daily(a, b, HydrationRecord.VOLUME_TOTAL) {
            listOf(it[HydrationRecord.VOLUME_TOTAL]?.inLiters) }
        "food" -> daily(a, b, NutritionRecord.ENERGY_TOTAL, NutritionRecord.PROTEIN_TOTAL,
            NutritionRecord.TOTAL_CARBOHYDRATE_TOTAL, NutritionRecord.TOTAL_FAT_TOTAL) {
            listOf(it[NutritionRecord.ENERGY_TOTAL]?.inKilocalories,
                it[NutritionRecord.PROTEIN_TOTAL]?.inGrams,
                it[NutritionRecord.TOTAL_CARBOHYDRATE_TOTAL]?.inGrams,
                it[NutritionRecord.TOTAL_FAT_TOTAL]?.inGrams) }
        "heart" -> daily(a, b, HeartRateRecord.BPM_AVG, HeartRateRecord.BPM_MIN, HeartRateRecord.BPM_MAX) {
            listOf(it[HeartRateRecord.BPM_AVG]?.toDouble(), it[HeartRateRecord.BPM_MIN]?.toDouble(),
                it[HeartRateRecord.BPM_MAX]?.toDouble()) }
        "resting" -> daily(a, b, RestingHeartRateRecord.BPM_AVG) {
            listOf(it[RestingHeartRateRecord.BPM_AVG]?.toDouble()) }
        "speed" -> daily(a, b, SpeedRecord.SPEED_AVG, SpeedRecord.SPEED_MAX) {
            listOf(it[SpeedRecord.SPEED_AVG]?.inKilometersPerHour,
                it[SpeedRecord.SPEED_MAX]?.inKilometersPerHour) }
        "power" -> daily(a, b, PowerRecord.POWER_AVG, PowerRecord.POWER_MAX) {
            listOf(it[PowerRecord.POWER_AVG]?.inWatts, it[PowerRecord.POWER_MAX]?.inWatts) }

        "vo2" -> all<Vo2MaxRecord>(a, b).map { row(it.time, it.vo2MillilitersPerMinuteKilogram) }
        "hrv" -> all<HeartRateVariabilityRmssdRecord>(a, b).map { row(it.time, it.heartRateVariabilityMillis) }
        "oxygen" -> all<OxygenSaturationRecord>(a, b).map { row(it.time, it.percentage.value) }
        "breath" -> all<RespiratoryRateRecord>(a, b).map { row(it.time, it.rate) }
        "pressure" -> all<BloodPressureRecord>(a, b).map {
            row(it.time, it.systolic.inMillimetersOfMercury, it.diastolic.inMillimetersOfMercury) }
        "weight" -> all<WeightRecord>(a, b).map { row(it.time, it.weight.inKilograms) }
        "fat" -> all<BodyFatRecord>(a, b).map { row(it.time, it.percentage.value) }
        "lean" -> all<LeanBodyMassRecord>(a, b).map { row(it.time, it.mass.inKilograms) }
        "bone" -> all<BoneMassRecord>(a, b).map { row(it.time, it.mass.inKilograms) }
        "bodyWater" -> all<BodyWaterMassRecord>(a, b).map { row(it.time, it.mass.inKilograms) }
        "bmr" -> all<BasalMetabolicRateRecord>(a, b).map {
            row(it.time, it.basalMetabolicRate.inKilocaloriesPerDay) }
        "height" -> all<HeightRecord>(a, b).map { row(it.time, it.height.inMeters * 100) }
        "temperature" -> all<BodyTemperatureRecord>(a, b).map { row(it.time, it.temperature.inCelsius) }
        "glucose" -> all<BloodGlucoseRecord>(a, b).map { row(it.time, it.level.inMillimolesPerLiter) }

        "sleep" -> all<SleepSessionRecord>(a, b).map { s ->
            fun hours(vararg stage: Int) = s.stages.filter { it.stage in stage }
                .sumOf { it.endTime.toEpochMilli() - it.startTime.toEpochMilli() } / 3600000.0
            val length = (s.endTime.toEpochMilli() - s.startTime.toEpochMilli()) / 3600000.0
            val deep = hours(SleepSessionRecord.STAGE_TYPE_DEEP)
            val light = hours(SleepSessionRecord.STAGE_TYPE_LIGHT)
            val rem = hours(SleepSessionRecord.STAGE_TYPE_REM)
            val awake = hours(SleepSessionRecord.STAGE_TYPE_AWAKE,
                SleepSessionRecord.STAGE_TYPE_AWAKE_IN_BED, SleepSessionRecord.STAGE_TYPE_OUT_OF_BED)
            mapOf("t" to s.startTime.toEpochMilli(), "e" to s.endTime.toEpochMilli(),
                "v" to listOf((length - awake).coerceAtLeast(0.0), deep, light, rem, awake))
        }
        "exercise" -> all<ExerciseSessionRecord>(a, b).map {
            mapOf("t" to it.startTime.toEpochMilli(), "e" to it.endTime.toEpochMilli(),
                "v" to listOf((it.endTime.toEpochMilli() - it.startTime.toEpochMilli()) / 60000.0),
                "n" to (it.title?.takeIf(String::isNotBlank) ?: exerciseName(it.exerciseType)),
                "s" to it.metadata.dataOrigin.packageName)
        }
        "cycle" -> all<MenstruationPeriodRecord>(a, b).map {
            val days = (it.endTime.toEpochMilli() - it.startTime.toEpochMilli()) / 86400000.0
            mapOf("t" to it.startTime.toEpochMilli(), "e" to it.endTime.toEpochMilli(),
                "v" to listOf(Math.ceil(days)))
        }
        else -> emptyList()
    }

    /** Tallene for én treningsøkt, så langt brukeren har gitt tilgang. */
    private suspend fun session(from: Long, to: Long): Map<String, Double> {
        val ok = permissions()
        val want = listOf(
            Triple("kcal", "total", TotalCaloriesBurnedRecord.ENERGY_TOTAL),
            Triple("km", "distance", DistanceRecord.DISTANCE_TOTAL),
            Triple("steps", "steps", StepsRecord.COUNT_TOTAL),
            Triple("avg", "heart", HeartRateRecord.BPM_AVG),
            Triple("max", "heart", HeartRateRecord.BPM_MAX),
            Triple("speed", "speed", SpeedRecord.SPEED_AVG),
            Triple("power", "power", PowerRecord.POWER_AVG))
            .filter { readPermission(it.second) in ok }
        if (want.isEmpty()) return emptyMap()
        val r = client.aggregate(AggregateRequest(want.map { it.third }.toSet(),
            TimeRangeFilter.between(Instant.ofEpochMilli(from), Instant.ofEpochMilli(to))))
        val out = mutableMapOf<String, Double>()
        for ((name, _, metric) in want) {
            when (val v = r[metric]) {
                is Energy -> v.inKilocalories
                is androidx.health.connect.client.units.Length -> v.inKilometers
                is Long -> v.toDouble()
                is androidx.health.connect.client.units.Velocity -> v.inKilometersPerHour
                is androidx.health.connect.client.units.Power -> v.inWatts
                else -> null
            }?.let { out[name] = it }
        }
        return out
    }

    private fun exerciseName(type: Int) = when (type) {
        ExerciseSessionRecord.EXERCISE_TYPE_WALKING -> "Gåtur"
        ExerciseSessionRecord.EXERCISE_TYPE_RUNNING -> "Løping"
        ExerciseSessionRecord.EXERCISE_TYPE_RUNNING_TREADMILL -> "Tredemølle"
        ExerciseSessionRecord.EXERCISE_TYPE_BIKING -> "Sykling"
        ExerciseSessionRecord.EXERCISE_TYPE_BIKING_STATIONARY -> "Spinning"
        ExerciseSessionRecord.EXERCISE_TYPE_HIKING -> "Fottur"
        ExerciseSessionRecord.EXERCISE_TYPE_SKIING -> "Ski"
        ExerciseSessionRecord.EXERCISE_TYPE_SNOWBOARDING -> "Snøbrett"
        ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_POOL,
        ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_OPEN_WATER -> "Svømming"
        ExerciseSessionRecord.EXERCISE_TYPE_STRENGTH_TRAINING,
        ExerciseSessionRecord.EXERCISE_TYPE_WEIGHTLIFTING -> "Styrketrening"
        ExerciseSessionRecord.EXERCISE_TYPE_CALISTHENICS -> "Kroppsvekttrening"
        ExerciseSessionRecord.EXERCISE_TYPE_HIGH_INTENSITY_INTERVAL_TRAINING -> "Intervaller"
        ExerciseSessionRecord.EXERCISE_TYPE_ELLIPTICAL -> "Ellipsemaskin"
        ExerciseSessionRecord.EXERCISE_TYPE_ROWING,
        ExerciseSessionRecord.EXERCISE_TYPE_ROWING_MACHINE -> "Roing"
        ExerciseSessionRecord.EXERCISE_TYPE_STAIR_CLIMBING,
        ExerciseSessionRecord.EXERCISE_TYPE_STAIR_CLIMBING_MACHINE -> "Trappegåing"
        ExerciseSessionRecord.EXERCISE_TYPE_SOCCER -> "Fotball"
        ExerciseSessionRecord.EXERCISE_TYPE_HANDBALL -> "Håndball"
        ExerciseSessionRecord.EXERCISE_TYPE_TENNIS -> "Tennis"
        ExerciseSessionRecord.EXERCISE_TYPE_GOLF -> "Golf"
        ExerciseSessionRecord.EXERCISE_TYPE_DANCING -> "Dans"
        ExerciseSessionRecord.EXERCISE_TYPE_YOGA -> "Yoga"
        ExerciseSessionRecord.EXERCISE_TYPE_PILATES -> "Pilates"
        ExerciseSessionRecord.EXERCISE_TYPE_STRETCHING -> "Tøying"
        else -> "Trening"
    }

    // ---- Skriving ----

    /** Samme id erstatter det appen har lagt inn før. */
    private suspend fun write(upsert: List<Map<String, Any?>>, delete: List<Map<String, Any?>>) {
        val now = System.currentTimeMillis()
        val zone = ZoneId.systemDefault()
        val records: List<Record> = upsert.map { m ->
            val a = Instant.ofEpochMilli((m["start"] as Number).toLong())
            val b = Instant.ofEpochMilli((m["end"] as Number).toLong())
            val za = zone.rules.getOffset(a)
            val zb = zone.rules.getOffset(b)
            val meta = Metadata.manualEntry(m["id"] as String, now)
            fun num(key: String) = (m[key] as Number?)?.toDouble()
            when (m["type"]) {
                "exercise" -> ExerciseSessionRecord(a, za, b, zb, meta,
                    // Navnene er de samme som TripKind i lib/trip.dart.
                    when (m["trip"]) {
                        "walk" -> ExerciseSessionRecord.EXERCISE_TYPE_WALKING
                        "jog", "run" -> ExerciseSessionRecord.EXERCISE_TYPE_RUNNING
                        "hike" -> ExerciseSessionRecord.EXERCISE_TYPE_HIKING
                        "bike" -> ExerciseSessionRecord.EXERCISE_TYPE_BIKING
                        "ski" -> ExerciseSessionRecord.EXERCISE_TYPE_SKIING
                        else -> if (m["interval"] == true)
                            ExerciseSessionRecord.EXERCISE_TYPE_HIGH_INTENSITY_INTERVAL_TRAINING
                        else ExerciseSessionRecord.EXERCISE_TYPE_STRENGTH_TRAINING
                    },
                    title = m["title"] as String, notes = m["notes"] as String?)
                "food" -> NutritionRecord(a, za, b, zb, meta, name = "Matdagbok",
                    energy = num("kcal")?.let(Energy::kilocalories),
                    protein = num("protein")?.let(Mass::grams),
                    totalCarbohydrate = num("carbs")?.let(Mass::grams),
                    totalFat = num("fat")?.let(Mass::grams),
                    dietaryFiber = num("fiber")?.let(Mass::grams),
                    // Salt er natriumklorid. 1 g natrium tilsvarer 2,5 g salt.
                    sodium = num("salt")?.let { Mass.grams(it / 2.5) })
                "water" -> HydrationRecord(a, za, b, zb, Volume.milliliters(num("ml")!!), meta)
                "weight" -> WeightRecord(a, za, Mass.kilograms(num("value")!!), meta)
                "fat" -> BodyFatRecord(a, za, Percentage(num("value")!!), meta)
                else -> throw IllegalArgumentException("${m["type"]}")
            }
        }
        for (part in records.chunked(500)) client.insertRecords(part)
        for ((type, list) in delete.groupBy { it["type"] as String })
            client.deleteRecords(types.getValue(type), emptyList(), list.map { it["id"] as String })
    }
}
