import os, shutil, numpy as np, tensorflow as tf
from tensorflow.keras import layers, regularizers
from tensorflow.keras.applications import EfficientNetB0
from tensorflow.keras.callbacks import (
    EarlyStopping, ReduceLROnPlateau, ModelCheckpoint
)
from sklearn.model_selection import train_test_split
import matplotlib.pyplot as plt

# ── 1. Yollar ─────────────────────────────────────────────────────────────
SRC  = '/content/drive/MyDrive/GlowScan/dataset_original'
DEST = '/content/product_data'

if os.path.exists(DEST):
    shutil.rmtree(DEST)
shutil.copytree(SRC, DEST)
print("✅ Dataset kopyalandı:", sorted(os.listdir(DEST)))

# ── 2. Konfigürasyon ──────────────────────────────────────────────────────
IMG_SIZE    = 224
BATCH       = 16
EPOCHS_1    = 20
EPOCHS_2    = 35
NUM_CLASSES = 30
SEED        = 42

# ── 3. Veri yükleme — train/val/test ayırımı ──────────────────────────────
# Tüm veriyi yükle, sonra böl (veri sızıntısını önler)
full_ds = tf.keras.utils.image_dataset_from_directory(
    DEST,
    seed=SEED,
    image_size=(IMG_SIZE, IMG_SIZE),
    batch_size=None,          # tek tek yükle, batch'leme sonra yapılır
    label_mode='int',
    shuffle=True,
)
class_names = full_ds.class_names
print(f"✅ {len(class_names)} sınıf: {class_names}")

# 70 / 15 / 15 olarak böl
total      = len(full_ds)
n_train    = int(total * 0.70)
n_val      = int(total * 0.15)
n_test     = total - n_train - n_val

train_raw = full_ds.take(n_train)
val_raw   = full_ds.skip(n_train).take(n_val)
test_raw  = full_ds.skip(n_train + n_val)

print(f"  Eğitim: {n_train}  |  Doğrulama: {n_val}  |  Test: {n_test} örnek")

# ── 4. Ön işleme & artırma ────────────────────────────────────────────────
augment = tf.keras.Sequential([
    layers.RandomFlip('horizontal'),
    layers.RandomRotation(0.20),
    layers.RandomZoom(0.20),
    layers.RandomTranslation(0.10, 0.10),
    layers.RandomBrightness(0.20),
    layers.RandomContrast(0.15),
], name='augmentation')

def preprocess(img, lbl):
    img = tf.cast(img, tf.float32)
    img = tf.keras.applications.efficientnet.preprocess_input(img)
    return img, lbl

def preprocess_train(img, lbl):
    img, lbl = preprocess(img, lbl)
    img = augment(img, training=True)
    return img, lbl

AUTOTUNE = tf.data.AUTOTUNE

train_ds = (train_raw
    .map(preprocess_train, num_parallel_calls=AUTOTUNE)
    .batch(BATCH)
    .cache()
    .prefetch(AUTOTUNE))

val_ds = (val_raw
    .map(preprocess, num_parallel_calls=AUTOTUNE)
    .batch(BATCH)
    .cache()
    .prefetch(AUTOTUNE))

test_ds = (test_raw
    .map(preprocess, num_parallel_calls=AUTOTUNE)
    .batch(BATCH)
    .prefetch(AUTOTUNE))

# ── 5. Model kurulumu ─────────────────────────────────────────────────────
backbone = EfficientNetB0(
    include_top=False,
    weights='imagenet',
    input_shape=(IMG_SIZE, IMG_SIZE, 3),
)
backbone.trainable = False

inputs = tf.keras.Input(shape=(IMG_SIZE, IMG_SIZE, 3))
x = backbone(inputs, training=False)
x = layers.GlobalAveragePooling2D()(x)
x = layers.BatchNormalization()(x)
x = layers.Dropout(0.5)(x)                              # daha güçlü dropout
x = layers.Dense(
    256, activation='relu',
    kernel_regularizer=regularizers.l2(1e-4)            # L2 düzenleme
)(x)
x = layers.Dropout(0.4)(x)
outputs = layers.Dense(NUM_CLASSES, activation='softmax')(x)
model = tf.keras.Model(inputs, outputs)

model.summary()

# ── 6. Aşama 1 — dondurulmuş omurga ──────────────────────────────────────
print("\n🔵 Aşama 1 başlıyor — sadece baş eğitimi...")
model.compile(
    optimizer=tf.keras.optimizers.Adam(learning_rate=1e-3),
    loss='sparse_categorical_crossentropy',
    metrics=['accuracy'],
)

h1 = model.fit(
    train_ds,
    validation_data=val_ds,
    epochs=EPOCHS_1,
    callbacks=[
        EarlyStopping(patience=5, restore_best_weights=True, verbose=1),
        ReduceLROnPlateau(factor=0.3, patience=3, min_lr=1e-6, verbose=1),
        ModelCheckpoint(
            '/content/product_phase1.keras',
            monitor='val_accuracy',
            save_best_only=True, verbose=1
        ),
    ],
)
p1_best = max(h1.history['val_accuracy'])
print(f"\n✅ Aşama 1 tamamlandı — en iyi val_accuracy: {p1_best:.2%}")

# ── 7. Aşama 2 — ince ayar ────────────────────────────────────────────────
print("\n🟣 Aşama 2 başlıyor — üst katmanlar açılıyor...")
backbone.trainable = True

# Son 20 katmanı aç, geri kalanları dondur
for layer in backbone.layers[:-20]:
    layer.trainable = False
# BatchNorm katmanlarını her zaman dondur (kararlılık için)
for layer in backbone.layers:
    if isinstance(layer, layers.BatchNormalization):
        layer.trainable = False

# Aktif eğitilebilir katman sayısını yazdır
trainable = sum(1 for l in model.layers if l.trainable)
print(f"  Eğitilebilir katman sayısı: {trainable}")

model.compile(
    optimizer=tf.keras.optimizers.Adam(learning_rate=5e-5),
    loss='sparse_categorical_crossentropy',
    metrics=['accuracy'],
)

h2 = model.fit(
    train_ds,
    validation_data=val_ds,
    epochs=EPOCHS_2,
    callbacks=[
        EarlyStopping(patience=7, restore_best_weights=True, verbose=1),
        ReduceLROnPlateau(factor=0.3, patience=3, min_lr=1e-7, verbose=1),
        ModelCheckpoint(
            '/content/product_best.keras',
            monitor='val_accuracy',
            save_best_only=True, verbose=1
        ),
    ],
)
p2_best = max(h2.history['val_accuracy'])
print(f"\n✅ Aşama 2 tamamlandı — en iyi val_accuracy: {p2_best:.2%}")

# ── 8. Test seti değerlendirmesi ──────────────────────────────────────────
print("\n📊 Test seti üzerinde değerlendirme yapılıyor...")
test_loss, test_acc = model.evaluate(test_ds, verbose=1)
print(f"\n🎯 Test Doğruluğu : {test_acc:.2%}")
print(f"🎯 Test Kaybı     : {test_loss:.4f}")

# ── 9. Eğitim eğrileri ────────────────────────────────────────────────────
all_acc     = h1.history['accuracy']     + h2.history['accuracy']
all_val_acc = h1.history['val_accuracy'] + h2.history['val_accuracy']
all_loss    = h1.history['loss']         + h2.history['loss']
all_val_loss= h1.history['val_loss']     + h2.history['val_loss']

fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(14, 5))
ax1.plot(all_acc,     label='Eğitim Doğruluğu')
ax1.plot(all_val_acc, label='Doğrulama Doğruluğu')
ax1.axvline(EPOCHS_1, color='gray', linestyle='--', label='Aşama 1→2')
ax1.set_title('Doğruluk')
ax1.legend()

ax2.plot(all_loss,     label='Eğitim Kaybı')
ax2.plot(all_val_loss, label='Doğrulama Kaybı')
ax2.axvline(EPOCHS_1, color='gray', linestyle='--', label='Aşama 1→2')
ax2.set_title('Kayıp')
ax2.legend()
plt.tight_layout()
plt.savefig('/content/training_curves.png', dpi=150)
plt.show()
print("✅ Eğitim eğrileri kaydedildi")

# ── 10. Etiketleri kaydet ─────────────────────────────────────────────────
with open('/content/labels.txt', 'w') as f:
    f.write('\n'.join(class_names))
print("✅ labels.txt kaydedildi")

# ── 11. TFLite'a dönüştür ────────────────────────────────────────────────
print("\n⚙️  TFLite dönüştürülüyor...")
converter = tf.lite.TFLiteConverter.from_keras_model(model)
converter.optimizations = [tf.lite.Optimize.DEFAULT]
tflite_model = converter.convert()

with open('/content/model.tflite', 'wb') as f:
    f.write(tflite_model)
size_mb = len(tflite_model) / 1024 / 1024
print(f"✅ model.tflite — {size_mb:.1f} MB")

# ── 12. Drive'a kaydet ────────────────────────────────────────────────────
DRIVE = '/content/drive/MyDrive/GlowScan'
shutil.copy('/content/model.tflite',         f'{DRIVE}/model.tflite')
shutil.copy('/content/labels.txt',           f'{DRIVE}/labels.txt')
shutil.copy('/content/product_best.keras',   f'{DRIVE}/product_best.keras')
shutil.copy('/content/training_curves.png',  f'{DRIVE}/training_curves.png')

print(f"""
╔══════════════════════════════════════════╗
║         EĞİTİM TAMAMLANDI               ║
╠══════════════════════════════════════════╣
║  Aşama 1 val_acc : {p1_best:.2%}              ║
║  Aşama 2 val_acc : {p2_best:.2%}              ║
║  Test doğruluğu  : {test_acc:.2%}              ║
║  Test kaybı      : {test_loss:.4f}              ║
║  TFLite boyutu   : {size_mb:.1f} MB               ║
╚══════════════════════════════════════════╝
""")
