# GlowScan — AI-Powered Cosmetic Ingredient Analyzer

GlowScan is an Android mobile application built with Flutter that uses on-device machine learning to help users understand cosmetic products and their ingredients based on their personal skin type.

## Features

- **Skin Type Detection** — Takes a selfie and classifies skin as Dry, Normal, or Oily using an EfficientNetV2S model
- **Product Recognition** — Scans product barcodes or searches by name to identify from a database of 30 products
- **Ingredient Analysis** — Evaluates every INCI ingredient using a curated EWG-based database
- **Personalized Scoring** — Calculates a compatibility score tailored to the user's detected skin type
- **Detailed Reports** — Shows beneficial and harmful ingredients, full INCI breakdown, and skin type suitability

## Scoring Formula

```
S = (Nf / Nt) × 60 − (Nh / Nt) × 30 + δs × 20 + δb × 10
```

| Symbol | Meaning |
|--------|---------|
| Nf | Number of favorable ingredients |
| Nh | Number of harmful ingredients |
| Nt | Total ingredients |
| δs | 1 if product is suitable for user's skin type |
| δb | 1 if brand is generally skin-friendly |

## Machine Learning Models

### Skin Type Classifier — EfficientNetV2S
- **Task:** 3-class image classification (Dry / Normal / Oily)
- **Dataset:** 10,217 images merged from 3 Kaggle datasets (ROI Dataset, Facial Skin Dataset, NormalDryOily)
- **Split:** 80% train / 10% validation / 10% test
- **Training:** 2-phase transfer learning on Google Colab A100 GPU (~2 hours)
  - Phase 1: Frozen backbone, trained top layers
  - Phase 2: Fine-tuned top layers of backbone
- **Deployment:** TFLite INT8 quantization

### Product Recognizer — EfficientNet-B0
- **Task:** 30-class image classification (P01–P30)
- **Dataset:** 30 cosmetic products, ~6 images/class, augmented to 70/15/15 split
- **Training:** 2-phase transfer learning (~45 min on Colab A100)
- **Regularization:** Dropout 0.5, L2 (1e-4), EarlyStopping, BatchNorm frozen during fine-tuning
- **Deployment:** TFLite INT8 quantization

### Models Evaluated
| Model | Accuracy |
|-------|----------|
| MobileNetV2 | 58% |
| MobileNetV3 | 61% |
| ResNet-50 | 65% |
| **EfficientNet-B0** | **72%** ✓ |

## Tech Stack

| Layer | Technology |
|-------|-----------|
| Mobile Framework | Flutter 3 / Dart |
| ML Inference | TensorFlow Lite (tflite_flutter) |
| Image Capture | camera, image_picker |
| Barcode Scanning | mobile_scanner |
| State Management | Provider |
| Local Storage | SharedPreferences |
| Training Environment | Python, Keras, Google Colab A100 |

## Project Structure

```
glowscan_app/
├── lib/
│   ├── main.dart               # App entry point & routing
│   ├── splash_screen.dart      # Splash screen
│   ├── profile_screen.dart     # Skin type detection (selfie)
│   ├── scan_screen.dart        # Product scan & search
│   └── result_screen.dart      # Ingredient analysis & score
├── assets/
│   ├── products.json           # 30 products with INCI data
│   ├── ingredients.json        # EWG ingredient database
│   ├── skin_labels.txt         # dry / normal / oily
│   └── product_labels.txt      # P01 – P30 labels
├── android/                    # Android configuration
└── ios/                        # iOS configuration
```

## Setup & Build

### Requirements
- Flutter SDK 3.x
- Android Studio / VS Code with Flutter extension
- Android device or emulator (API 21+)

### Run
```bash
flutter pub get
flutter run
```

### Build APK
```bash
flutter build apk --release
```

## Academic Context

Developed as a Third Year Project at **Bilecik Şeyh Edebali Üniversitesi**, Computer Engineering Department, 2025–2026.

**Author:** Hana Ealami
