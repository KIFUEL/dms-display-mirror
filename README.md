# DMS Display Mirror & Niri Display Manager

Un plugin para **DankMaterialShell** que proporciona un gestor de pantallas rápido e intuitivo para el compositor **Niri**, incluyendo duplicación acelerada por hardware con `wl-mirror` y soporte completo para perfiles de pantalla de DMS.

---

## ✨ Características

- **Disposición Rápida para Niri**:
  - **Extender**: Configura pantallas en escritorio extendido automáticamente.
  - **Duplicar**: Duplica cualquier pantalla usando `wl-mirror`.
  - **Solo Laptop**: Enciende la pantalla interna de la laptop y apaga monitores externos.
  - **Solo Externa**: Enciende los monitores externos y apaga la pantalla integrada.
- **Selección de Origen y Destino**:
  - Elige qué pantalla capturar (Origen) y en qué monitor mostrarla (Destino).
- **Perfiles de Pantalla DMS**:
  - Integración nativa con `DisplayConfigState` para activar perfiles guardados de DMS o conmutar el modo **Auto**.
- **Control de Monitores y Escalas**:
  - Interruptores ON/OFF individuales y selección rápida de escalas (`1.0x`, `1.25x`, `1.5x`, `2.0x`).
- **Barra Superior**:
  - Pill dinámico e interactivo para la DankBar.

---

## 📋 Requisitos

- **DankMaterialShell** >= 0.1.0
- **Niri** compositor
- **wl-mirror** (para duplicar pantallas):
  ```bash
  sudo pacman -S wl-mirror
  ```

---

## 🛠️ Instalación

Clona este repositorio directamente en la carpeta de plugins de DMS:

```bash
git clone https://github.com/TU_USUARIO/dms-display-mirror.config/DankMaterialShell/plugins/dms-display-mirror
```

Luego reinicia DMS:
```bash
dms restart
```

---

## 📄 Licencia

MIT License
