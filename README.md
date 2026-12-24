# CarSplit v0.2.0 (`NK-Carplay`)

Bộ tweak **Theos** hỗ trợ cả **Dopamine Rootless** và **Dopamine2-RootHide** (`arm64` + `arm64e`, `iOS 15.0+`) giúp đưa các ứng dụng iPhone lên màn hình CarPlay và chia **1–4 ô linh hoạt**.

> **Lưu ý an toàn:** Chỉ thao tác đổi app/chia ô phức tạp hoặc xem video khi xe đang đỗ an toàn.

---

## Tính năng chính (v0.2.0)

1. **Chia 1–4 ô linh hoạt (`CSLayoutEngine`)**:
   - `1` Toàn màn hình · `2` Trái|Phải · `3L` Lớn trái · `3R` Lớn phải · `3C` 3 cột dọc · `2×2` Lưới 4 ô.
   - Kéo trực tiếp thanh chia (dọc / ngang / tâm chữ thập ở chế độ `2×2`), nút phóng to (`⤢`), tải lại (`↻`), đổi app, đóng ô.
2. **Icon thật trên lưới màn hình chính CarPlay (`app/CarSplit.app` + hooks)**:
   - Companion app `CarSplit.app` với icon thiết kế sẵn (`120×120`, `167×167`, `180×180`), script `postinst`/`prerm` tự chạy `uicache`.
   - Hook an toàn tách group (`CarPlayDeclHook`, `CarPlayPolicyHook`) cho `CRCarPlayAppDeclaration` / `CRCarPlayAppPolicy` để hiện `com.carsplit.app` trên lưới CarPlay.
   - Vẫn giữ nút nổi **`Split`** kéo di chuyển được để dự phòng (giữ lâu nút `Split` sẽ gọi Mic tiếng Việt).
3. **Quản lý Audio Focus (`audiofocus/CarSplitAudio.dylib` + `CSAudioFocusManager`)**:
   - 3 chế độ chuyển ngay trên dock (`Std` / `Mix` / `Duck`):
     - **Mặc định iOS (`Std`)**
     - **Trộn âm thanh (`Mix`)**: phát song song 2 app (ví dụ YouTube + Maps).
     - **Chỉ đường ưu tiên (`Duck`)**: tự giảm nhẹ nhạc khi app bản đồ đọc chỉ đường.
   - Filter **tách riêng chỉ inject vào app bản đồ/nhạc/video** (`Google Maps`, `Apple Maps`, `Vietmap`, `Waze`, `YouTube`, `Spotify`, `Apple Music`, `Zing MP3`, `NhacCuaTui`) — **không inject vào app ngân hàng**.
4. **Tối ưu nhiệt độ (`CSThermalManager`)**:
   - Theo dõi `NSProcessInfoThermalStateDidChangeNotification` (`Mát` / `Ấm` / `Nóng` / `Quá nóng`) với chấm màu trực tiếp trên dock.
   - Tự **hạ độ sáng màn hình iPhone** khi đang chiếu CarPlay và tự **khôi phục độ sáng gốc** khi ẩn/ngắt kết nối.
   - Khi máy đạt mức `Serious` / `Critical`, tự tạm dừng các ô ẩn hoặc ô phụ để hạ nhiệt nhanh (chỉ giữ ô đang phóng to hoặc ô chính).
5. **Hỗ trợ song song Rootless & RootHide (`src/CSPaths.h`)**:
   - Tự chuyển giữa `ROOT_PATH_NS(...)` (`rootless`) và `jbroot(...)` (`roothide`).
   - File `app/entitlements.plist` đã khai báo đủ 4 quyền RootHide (`platform-application`, `no-sandbox`, `storage.AppBundles`, `storage.AppDataContainers`).
   - GitHub Actions build song song **2 artifact riêng**:
     - `CarSplit-rootless-deb` (cho **Dopamine** thường)
     - `CarSplit-roothide-deb` (cho **Dopamine2-RootHide**)
6. **Ra lệnh tiếng Việt & Siri Shortcuts (`CSVoiceCommandManager` + `carsplit://`)**:
   - Do Siri gốc trên iOS 15–16 chưa hỗ trợ tiếng Việt đầy đủ, CarSplit tích hợp sẵn **`SFSpeechRecognizer` (`vi-VN`) + `AVAudioEngine`**, bấm nút **Mic** trên dock (hoặc giữ lâu nút nổi **`Split`**) để ra lệnh tiếng Việt có dấu hoặc không dấu:
     - `"chia 1 ô"`, `"chia 2 ô"`, `"chia 3 ô"`, `"ba cột"`, `"chia 4 ô"`
     - `"mở YouTube ô 2"`, `"mở Vietmap ô 1"`, `"mở Google Maps"`, `"mở Spotify"`, `"mở nhạc"` *(tự nhận diện thêm theo tên app đã cài)*
     - `"phóng to ô 1"`, `"thu nhỏ"`, `"đóng ô 2"`, `"tải lại ô 1"`, `"đặt lại tỉ lệ"`, `"ẩn split"`
     - `"trộn âm thanh"`, `"chỉ đường ưu tiên"`, `"âm thanh mặc định"`, `"giảm nhiệt"`
   - Hỗ trợ **URL Scheme `carsplit://`** để gắn vào app **Phím tắt (Shortcuts) / Siri** trên iOS:
     - `carsplit://toggle` · `carsplit://show` · `carsplit://hide`
     - `carsplit://layout?mode=5` *(0=1 ô, 1=2 ô, 2=3L, 3=3R, 4=3C, 5=2×2)*
     - `carsplit://open?bundle=com.google.ios.youtube&pane=1`
     - `carsplit://audio?mode=2` *(0=Std, 1=Mix, 2=Duck)*
     - `carsplit://dim`
     - `carsplit://say?text=chia%204%20o`

---

## Cài đặt

- **Trên Dopamine Rootless**: tải **`CarSplit-rootless-deb`** → mở bằng **Sileo / Filza** (hoặc `sudo dpkg -i ... && sbreload`).
- **Trên Dopamine2-RootHide**: tải **`CarSplit-roothide-deb`** → **bắt buộc cài qua Sileo / Zebra / apt** (không cài bằng `dpkg -i` trần để trình quản lý tạo đúng symlink `.jbroot`).

## Build thủ công từ dòng lệnh (nếu có Theos + `roothide/theos`)

```bash
# Bản Dopamine Rootless
make clean && make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless

# Bản Dopamine2-RootHide
make clean && make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=roothide
```

## Debug trên iPhone

```bash
oslog -p SpringBoard | grep CarSplit
```
- Xem thêm các class/selector thực tế trên iOS 15.x vs 16.x bằng **FLEX** / **class-dump** nếu cần điều chỉnh `src/CSSceneHostManager.m` hoặc hook `CarPlayDeclHook` / `CarPlayPolicyHook` trong `Tweak.x`.
