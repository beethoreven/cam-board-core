# 中文

## cam-board-core — 兩端共用的規則

cam-board 的看板端（手機）和鄉民端（電腦）共用的純 Dart 套件，套件名稱 `cam_board_core`。這份文件分成兩個獨立的部分，請依需求閱讀:

- **[專案報告](#專案報告)**：這個套件放了什麼、為什麼把規則集中在這裡。
- **[架設 SOP](#架設-sop)**：怎麼拿到程式碼並跑測試。

這兩部分刻意分開，不要交叉閱讀；報告是背景知識，SOP 是操作手冊。

---

## 專案報告

### 這是什麼

兩端怎麼互相說話、每一端現在能做什麼、什麼時候該放棄，這些「規則」都寫在這裡。它不依賴 Flutter，也不碰網路、鏡頭、視窗，所以每一條規則都能單獨測試。

### 系統架構

```
cam-board/                 ← meta-repo，本身不部署
├── cam-board-core/        ← 本 repo：兩端共用的規則
├── cam-board-client/      ← 看板端（Android），引用本套件
├── cam-board-host/        ← 鄉民端（macOS），引用本套件
└── cam-board-web/         ← 網站
```

兩個 app 用相對路徑 `../cam-board-core` 引用這個套件。

### 為什麼規則放在這裡，而不是寫在 app 裡

鏡頭、視訊、區域網路在自動測試裡都是假的，寫在 app 裡的邏輯很難驗證。把「這個動作現在合不合法」「等多久算卡住」這類判斷抽成不碰外界的類別，app 只負責在動手之前先問它、再去操作真的網路和畫面。新增行為時先在這裡加規則和測試，再到 app 接上。

### 兩端的版本要一致

每一則開場的訊息都帶通訊協定版本（`protocolVersion`），兩端不同就在那一步拒絕並請使用者更新。訊息格式有不相容的改動時要遞增這個數字。這是刻意的：兩端沒有伺服器可以協調，只能在連上的當下就擋。

### 網路不可靠時由誰來救

心跳多久沒回應算卡住、照片最多補送幾次、多久沒有新畫面要重建視訊、連續幾次失敗才放棄，這些數值和判斷集中在 `recovery.dart`。集中的原因是兩端必須用同一組數字，否則一邊還在等、另一邊已經放棄。

### 檔案結構

| 檔案（`lib/src/`） | 內容 |
|---|---|
| `signal_message.dart` | 兩端交換的訊息格式與通訊協定版本 |
| `board_session.dart`、`viewer_session.dart` | 看板端、鄉民端各自的狀態與合法的轉換 |
| `board_info.dart`、`board_directory.dart` | 一個看板的描述、鄉民端的看板清單 |
| `recovery.dart` | 卡住時何時重試、何時放棄 |
| `recording.dart` | 抄錄：檔名、補送、去重、誰收到了 |
| `pairing.dart` | 配對碼的產生與檢查 |
| `lan_address.dart` | 哪些位址算區域網路 |
| `message_size_guard.dart` | 從連線上的原始資料算出一則訊息多大，超過就該斷線 |
| `candidate_gate.dart`、`connect_progress.dart` | 建立視訊連線時的順序與失敗原因 |
| `raw_frame.dart` | 抄錄照片的原始畫面格式 |
| `focus_control.dart`、`zoom.dart` | 看板端鏡頭的對焦與縮放規則 |
| `view_geometry.dart` | 鄉民端視窗該多大 |

### 已知限制

- 只定義規則，不做任何加密或連線；那些在兩個 app 裡。
- 不驗證對方的身分：同一個區域網路上的裝置都被當成可以連的對象。

---

# 架設 SOP / Setup Guide

## Part A. 拿到程式碼

這個套件要放在 meta-repo 裡才能被兩個 app 引用，所以從 meta-repo 拿：

```bash
git clone --recurse-submodules https://github.com/beethoreven/cam-board.git
```

## Part B. 安裝工具並跑測試

### 1. 安裝 FVM 與專案固定的 Flutter 版本

FVM 是管理 Flutter／Dart 版本的工具，版本寫在 meta-repo 根目錄的 `.fvmrc`。

```bash
dart pub global activate fvm
```

```bash
fvm install
```

### 2. 跑測試與靜態檢查

在 `cam-board-core` 資料夾裡：

```bash
fvm dart test
```

```bash
fvm dart analyze
```

## Part C. 環境變數總覽

這個套件不使用任何環境變數。

---

# English

## cam-board-core — rules shared by both sides

A pure Dart package shared by cam-board's board side (phone) and viewer side (computer); the package name is `cam_board_core`. This document has two independent parts; read whichever you need:

- **[Project Report](#project-report)**: what the package contains and why the rules live here.
- **[Setup Guide](#setup-guide)**: how to get the code and run the tests.

The two parts are deliberately separate; do not read them interleaved. The report is background, the guide is an operating manual.

---

## Project Report

### What This Is

How the two sides talk to each other, what each side may do right now, and when to give up: these rules are written here. The package does not depend on Flutter and touches no network, camera or window, so every rule can be tested on its own.

### System Architecture

```
cam-board/                 ← meta-repo, not deployed itself
├── cam-board-core/        ← this repo: rules shared by both sides
├── cam-board-client/      ← board side (Android), uses this package
├── cam-board-host/        ← viewer side (macOS), uses this package
└── cam-board-web/         ← website
```

Both apps reference this package by the relative path `../cam-board-core`.

### Why the rules live here instead of in the apps

Camera, video and the local network are all faked in automated tests, so logic written inside the apps is hard to verify. Decisions such as "is this action allowed now" and "how long counts as stuck" are pulled out into classes that touch nothing external; the apps only ask them before acting and then operate the real network and screen. New behaviour gets its rule and tests here first, then is wired into the apps.

### Both sides must run the same version

Every opening message carries the protocol version (`protocolVersion`); if the two sides differ, the connection is refused at that step and the user is asked to update. The number is bumped whenever the message format changes incompatibly. This is deliberate: with no server to coordinate, the mismatch can only be caught at connection time.

### Who recovers when the network is unreliable

How long without a heartbeat reply counts as stuck, how many times a photo is resent, how long without a new frame before video is rebuilt, how many failures in a row before giving up: these values and decisions are gathered in `recovery.dart`. They are gathered because both sides must use the same numbers, otherwise one keeps waiting while the other has already given up.

### File Structure

| File (`lib/src/`) | Contents |
|---|---|
| `signal_message.dart` | Message formats exchanged by the two sides, and the protocol version |
| `board_session.dart`, `viewer_session.dart` | State and legal transitions of the board side and the viewer side |
| `board_info.dart`, `board_directory.dart` | Description of a board; the viewer's board list |
| `recovery.dart` | When to retry and when to give up while stuck |
| `recording.dart` | Recording: file names, resends, de-duplication, who received what |
| `pairing.dart` | Generating and checking the pairing code |
| `lan_address.dart` | Which addresses count as the local network |
| `message_size_guard.dart` | Works out a message's size from the raw bytes on the wire, so oversized ones can be cut off |
| `candidate_gate.dart`, `connect_progress.dart` | Ordering while setting up video, and failure reasons |
| `raw_frame.dart` | Raw frame format of recorded photos |
| `focus_control.dart`, `zoom.dart` | Focus and zoom rules for the board's camera |
| `view_geometry.dart` | How large the viewer's window should be |

### Known Limitations

- It only defines rules; it performs no encryption or networking. Those are in the two apps.
- It does not verify the peer's identity: any device on the same local network is treated as connectable.

---

# Setup Guide

## Part A. Get the code

The package must sit inside the meta-repo to be referenced by the two apps, so get it from the meta-repo:

```bash
git clone --recurse-submodules https://github.com/beethoreven/cam-board.git
```

## Part B. Install the tools and run the tests

### 1. Install FVM and the Flutter version the project pins

FVM is a Flutter/Dart version manager; the version is in `.fvmrc` at the root of the meta-repo.

```bash
dart pub global activate fvm
```

```bash
fvm install
```

### 2. Run the tests and static analysis

Inside the `cam-board-core` folder:

```bash
fvm dart test
```

```bash
fvm dart analyze
```

## Part C. Environment variables

This package uses no environment variables.
