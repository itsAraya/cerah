# Aset Model PaddleOCR ONNX (Opsional — Auto-Aktif Jika Dibundel)

Direktori ini disiapkan untuk model mobile **PP-OCRv4 (ONNX)** yang dijalankan 100% offline oleh `PaddleOnnxOcrRunner.kt` melalui `onnxruntime-android`.

## Penamaan File Model Wajib
Jika ingin mengaktifkan inferensi PaddleOCR ONNX secara penuh di dalam APK, letakkan 3 file berikut di folder ini (`android/app/src/main/assets/ocr/`):

1. `det.onnx` — Model deteksi teks (`ch_PP-OCRv4_det.onnx`, ~4.6 MB)
2. `rec.onnx` — Model pengenalan Latin/Angka (`en_PP-OCRv4_mobile_rec.onnx`, ~8.6 MB)
3. `en_dict.txt` — Kamus karakter Latin & angka PP-OCR (~1 KB, satu karakter per baris)

## Perilaku Fallback Otomatis
Apabila salah satu file di atas belum ada di folder ini (untuk menjaga ukuran APK tetap ringan), `PaddleOnnxOcrRunner.isAvailable()` akan mengembalikan `false` secara aman dan Cerah otomatis memakai **Google ML Kit On-Device OCR + Dual-Pass Image Pre-processing** tanpa error.
