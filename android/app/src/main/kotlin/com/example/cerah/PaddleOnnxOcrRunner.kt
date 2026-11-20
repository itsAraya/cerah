package com.example.cerah

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.RectF
import java.io.BufferedReader
import java.io.InputStreamReader
import java.nio.FloatBuffer
import java.util.ArrayDeque
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Runner native offline PaddleOCR (PP-OCRv4 Mobile ONNX) menggunakan `onnxruntime-android`.
 *
 * - Memeriksa keberadaan aset `ocr/det.onnx`, `ocr/rec.onnx`, dan `ocr/en_dict.txt`.
 * - Memuat [OrtSession] secara lazy & ter-cache untuk menghindari reload tiap scan.
 * - Seluruh [OnnxTensor], [OrtSession.Result], dan [Bitmap] wajib ditutup / di-recycle agar bebas OOM.
 * - Nol logging teks hasil OCR sesuai aturan privasi mutlak GEMINI.md.
 */
class PaddleOnnxOcrRunner(private val appContext: Context) {

    companion object {
        private const val ASSET_DET_MODEL = "ocr/det.onnx"
        private const val ASSET_REC_MODEL = "ocr/rec.onnx"
        private const val ASSET_DICT = "ocr/en_dict.txt"

        private const val DET_MAX_SIDE = 960
        private const val DET_THRESHOLD = 0.3f
        private const val REC_HEIGHT = 48
        private const val REC_MAX_WIDTH = 320
        private const val MIN_BOX_PIXELS = 12
    }

    private val lock = Any()
    private var ortEnv: OrtEnvironment? = null
    private var detSession: OrtSession? = null
    private var recSession: OrtSession? = null
    private var dictionary: List<String>? = null
    private var availabilityChecked = false
    private var modelsPresent = false

    fun isAvailable(): Boolean {
        synchronized(lock) {
            if (!availabilityChecked) {
                modelsPresent = assetExists(ASSET_DET_MODEL) &&
                    assetExists(ASSET_REC_MODEL) &&
                    assetExists(ASSET_DICT)
                availabilityChecked = true
            }
            return modelsPresent
        }
    }

    fun recognizeLines(imagePath: String): List<Map<String, Any>> {
        if (!isAvailable() || imagePath.isBlank()) {
            return emptyList()
        }

        ensureSessionsLoaded()
        val env = ortEnv ?: return emptyList()
        val det = detSession ?: return emptyList()
        val rec = recSession ?: return emptyList()
        val dict = dictionary ?: return emptyList()

        val sourceBitmap = BitmapFactory.decodeFile(imagePath) ?: return emptyList()
        try {
            val boxes = runDetection(env, det, sourceBitmap)
            if (boxes.isEmpty()) {
                return emptyList()
            }

            val results = ArrayList<Map<String, Any>>(boxes.size)
            for (box in boxes) {
                val left = box.left.toInt().coerceIn(0, max(0, sourceBitmap.width - 1))
                val top = box.top.toInt().coerceIn(0, max(0, sourceBitmap.height - 1))
                val right = box.right.toInt().coerceIn(left + 1, sourceBitmap.width)
                val bottom = box.bottom.toInt().coerceIn(top + 1, sourceBitmap.height)
                val cropW = right - left
                val cropH = bottom - top
                if (cropW < 4 || cropH < 4) continue

                val crop = Bitmap.createBitmap(sourceBitmap, left, top, cropW, cropH)
                try {
                    val recognized = runRecognition(env, rec, dict, crop).trim()
                    if (recognized.isNotEmpty()) {
                        results.add(
                            mapOf(
                                "text" to recognized,
                                "left" to left.toDouble(),
                                "top" to top.toDouble(),
                                "right" to right.toDouble(),
                                "bottom" to bottom.toDouble(),
                            ),
                        )
                    }
                } finally {
                    if (!crop.isRecycled) {
                        crop.recycle()
                    }
                }
            }
            return results
        } finally {
            if (!sourceBitmap.isRecycled) {
                sourceBitmap.recycle()
            }
        }
    }

    fun close() {
        synchronized(lock) {
            try {
                detSession?.close()
            } catch (_: Exception) {
                // Abaikan error penutupan
            }
            try {
                recSession?.close()
            } catch (_: Exception) {
                // Abaikan error penutupan
            }
            detSession = null
            recSession = null
            dictionary = null
            ortEnv = null
        }
    }

    private fun assetExists(assetPath: String): Boolean {
        return try {
            appContext.assets.open(assetPath).use { true }
        } catch (_: Exception) {
            false
        }
    }

    private fun ensureSessionsLoaded() {
        synchronized(lock) {
            if (detSession != null && recSession != null && dictionary != null) {
                return
            }

            val env = ortEnv ?: OrtEnvironment.getEnvironment().also { ortEnv = it }
            val sessionOptions = OrtSession.SessionOptions().apply {
                setIntraOpNumThreads(2)
            }

            try {
                if (detSession == null) {
                    val detBytes = appContext.assets.open(ASSET_DET_MODEL).use { it.readBytes() }
                    detSession = env.createSession(detBytes, sessionOptions)
                }
                if (recSession == null) {
                    val recBytes = appContext.assets.open(ASSET_REC_MODEL).use { it.readBytes() }
                    recSession = env.createSession(recBytes, sessionOptions)
                }
                if (dictionary == null) {
                    val loaded = ArrayList<String>(128)
                    loaded.add("") // index 0 = CTC blank
                    appContext.assets.open(ASSET_DICT).use { stream ->
                        BufferedReader(InputStreamReader(stream, Charsets.UTF_8)).useLines { lines ->
                            for (line in lines) {
                                loaded.add(line)
                            }
                        }
                    }
                    loaded.add(" ")
                    dictionary = loaded
                }
            } finally {
                sessionOptions.close()
            }
        }
    }

    private fun runDetection(
        env: OrtEnvironment,
        session: OrtSession,
        bitmap: Bitmap,
    ): List<RectF> {
        val srcW = bitmap.width
        val srcH = bitmap.height
        val ratio = min(1.0f, DET_MAX_SIDE.toFloat() / max(srcW, srcH).toFloat())
        val resizedW = max(32, ((srcW * ratio) / 32f).roundToInt() * 32)
        val resizedH = max(32, ((srcH * ratio) / 32f).roundToInt() * 32)

        val scaledBitmap = Bitmap.createScaledBitmap(bitmap, resizedW, resizedH, true)
        try {
            val pixels = IntArray(resizedW * resizedH)
            scaledBitmap.getPixels(pixels, 0, resizedW, 0, 0, resizedW, resizedH)

            val planeSize = resizedW * resizedH
            val inputData = FloatArray(3 * planeSize)
            val mean = floatArrayOf(0.485f, 0.456f, 0.406f)
            val std = floatArrayOf(0.229f, 0.224f, 0.225f)

            for (i in 0 until planeSize) {
                val px = pixels[i]
                val r = ((px shr 16) and 0xFF) / 255f
                val g = ((px shr 8) and 0xFF) / 255f
                val b = (px and 0xFF) / 255f
                inputData[i] = (r - mean[0]) / std[0]
                inputData[planeSize + i] = (g - mean[1]) / std[1]
                inputData[2 * planeSize + i] = (b - mean[2]) / std[2]
            }

            val inputName = session.inputNames.firstOrNull() ?: return emptyList()
            val shape = longArrayOf(1L, 3L, resizedH.toLong(), resizedW.toLong())

            OnnxTensor.createTensor(env, FloatBuffer.wrap(inputData), shape).use { inputTensor ->
                session.run(mapOf(inputName to inputTensor)).use { result ->
                    val rawOutput = result[0]?.value
                    val probMap = extract2dProbabilityMap(rawOutput) ?: return emptyList()
                    return extractBoundingBoxesFromMap(
                        probMap = probMap,
                        scaleX = srcW.toFloat() / resizedW.toFloat(),
                        scaleY = srcH.toFloat() / resizedH.toFloat(),
                        maxW = srcW.toFloat(),
                        maxH = srcH.toFloat(),
                    )
                }
            }
        } finally {
            if (scaledBitmap !== bitmap && !scaledBitmap.isRecycled) {
                scaledBitmap.recycle()
            }
        }
    }

    private fun extract2dProbabilityMap(rawOutput: Any?): Array<FloatArray>? {
        val batch4d = rawOutput as? Array<*> ?: return null
        val channels = batch4d.firstOrNull() as? Array<*> ?: return null
        val rows = channels.firstOrNull() as? Array<*> ?: return null
        val height = rows.size
        if (height == 0) return null
        val probMap = Array(height) { rowIdx ->
            (rows[rowIdx] as? FloatArray) ?: FloatArray(0)
        }
        return if (probMap[0].isNotEmpty()) probMap else null
    }

    private fun extractBoundingBoxesFromMap(
        probMap: Array<FloatArray>,
        scaleX: Float,
        scaleY: Float,
        maxW: Float,
        maxH: Float,
    ): List<RectF> {
        val h = probMap.size
        val w = probMap[0].size
        val visited = BooleanArray(w * h)
        val boxes = ArrayList<RectF>()
        val queue = ArrayDeque<Int>()

        for (y in 0 until h) {
            for (x in 0 until w) {
                val startIdx = y * w + x
                if (visited[startIdx] || probMap[y][x] < DET_THRESHOLD) continue

                visited[startIdx] = true
                queue.add(startIdx)
                var minX = x
                var maxX = x
                var minY = y
                var maxY = y
                var area = 0

                while (queue.isNotEmpty()) {
                    val idx = queue.removeFirst()
                    val cy = idx / w
                    val cx = idx % w
                    area++
                    if (cx < minX) minX = cx
                    if (cx > maxX) maxX = cx
                    if (cy < minY) minY = cy
                    if (cy > maxY) maxY = cy

                    val neighbors = intArrayOf(
                        if (cx > 0) idx - 1 else -1,
                        if (cx + 1 < w) idx + 1 else -1,
                        if (cy > 0) idx - w else -1,
                        if (cy + 1 < h) idx + w else -1,
                    )
                    for (nIdx in neighbors) {
                        if (nIdx < 0 || visited[nIdx]) continue
                        val ny = nIdx / w
                        val nx = nIdx % w
                        if (probMap[ny][nx] >= DET_THRESHOLD) {
                            visited[nIdx] = true
                            queue.add(nIdx)
                        }
                    }
                }

                if (area >= MIN_BOX_PIXELS) {
                    val padX = max(2f, (maxX - minX) * 0.04f)
                    val padY = max(2f, (maxY - minY) * 0.14f)
                    val rect = RectF(
                        ((minX - padX) * scaleX).coerceIn(0f, maxW),
                        ((minY - padY) * scaleY).coerceIn(0f, maxH),
                        ((maxX + 1 + padX) * scaleX).coerceIn(0f, maxW),
                        ((maxY + 1 + padY) * scaleY).coerceIn(0f, maxH),
                    )
                    if (rect.width() >= 6f && rect.height() >= 6f) {
                        boxes.add(rect)
                    }
                }
            }
        }
        return boxes
    }

    private fun runRecognition(
        env: OrtEnvironment,
        session: OrtSession,
        dict: List<String>,
        crop: Bitmap,
    ): String {
        val aspect = crop.width.toFloat() / max(1, crop.height).toFloat()
        val targetW = (REC_HEIGHT * aspect).roundToInt().coerceIn(16, REC_MAX_WIDTH)

        val resized = Bitmap.createScaledBitmap(crop, targetW, REC_HEIGHT, true)
        try {
            val pixels = IntArray(targetW * REC_HEIGHT)
            resized.getPixels(pixels, 0, targetW, 0, 0, targetW, REC_HEIGHT)

            val planeSize = targetW * REC_HEIGHT
            val inputData = FloatArray(3 * planeSize)
            for (i in 0 until planeSize) {
                val px = pixels[i]
                val r = (((px shr 16) and 0xFF) / 255f - 0.5f) / 0.5f
                val g = (((px shr 8) and 0xFF) / 255f - 0.5f) / 0.5f
                val b = ((px and 0xFF) / 255f - 0.5f) / 0.5f
                inputData[i] = r
                inputData[planeSize + i] = g
                inputData[2 * planeSize + i] = b
            }

            val inputName = session.inputNames.firstOrNull() ?: return ""
            val shape = longArrayOf(1L, 3L, REC_HEIGHT.toLong(), targetW.toLong())

            OnnxTensor.createTensor(env, FloatBuffer.wrap(inputData), shape).use { inputTensor ->
                session.run(mapOf(inputName to inputTensor)).use { result ->
                    val batch = result[0]?.value as? Array<*> ?: return ""
                    val timeSteps = batch.firstOrNull() as? Array<*> ?: return ""
                    return decodeCtcGreedy(timeSteps, dict)
                }
            }
        } finally {
            if (resized !== crop && !resized.isRecycled) {
                resized.recycle()
            }
        }
    }

    private fun decodeCtcGreedy(timeSteps: Array<*>, dict: List<String>): String {
        val sb = StringBuilder()
        var lastIndex = -1
        for (step in timeSteps) {
            val probs = step as? FloatArray ?: continue
            var bestIdx = 0
            var bestVal = Float.NEGATIVE_INFINITY
            for (i in probs.indices) {
                if (probs[i] > bestVal) {
                    bestVal = probs[i]
                    bestIdx = i
                }
            }
            if (bestIdx != 0 && bestIdx != lastIndex && bestIdx < dict.size) {
                sb.append(dict[bestIdx])
            }
            lastIndex = bestIdx
        }
        return sb.toString()
    }
}
