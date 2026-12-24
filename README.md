# CarSplit (Dopamine Rootless — 2 đến 4 ô linh hoạt cho CarPlay)

Khung dự án **Theos Rootless** (`arm64` + `arm64e`, `iOS 15.0+`) giúp đưa các ứng dụng iPhone lên màn hình CarPlay và chia **1 / 2 / 3 / 4 ô linh hoạt** với thanh kéo đổi tỉ lệ trực tiếp trên màn xe.

> **Lưu ý an toàn:** Chỉ thao tác đổi app/chia ô phức tạp hoặc xem video khi xe đang đỗ an toàn.

---

## Tính năng đã dựng sẵn trong khung code

- **6 chế độ bố cục (`CSLayoutEngine`)**:
  - `1` — Toàn màn hình (1 ô)
  - `2` — Chia đôi **Trái | Phải** (kéo đổi tỉ lệ `splitX`)
  - `3L` — **1 ô lớn Trái | 2 ô xếp dọc Phải** (kéo `splitX` & `splitY`)
  - `3R` — **2 ô xếp dọc Trái | 1 ô lớn Phải** (kéo `splitX` & `splitY`)
  - `3C` — **3 cột dọc** (kéo độc lập 2 thanh chia)
  - `2×2` — **4 ô lưới 2×2** (kéo thanh dọc, thanh ngang, hoặc **chấm xanh chính giữa** để đổi cả 2 chiều cùng lúc)
- **Nút nổi `Split`** trên màn hình CarPlay (kéo di chuyển được) để bật/ẩn overlay bất cứ lúc nào.
- **App Picker (`CSAppPickerView`)**: chọn ứng dụng trực tiếp trên màn CarPlay (ưu tiên danh sách yêu thích, đọc danh sách app đã cài qua `LSApplicationWorkspace`).
- **Từng ô (`CSPaneView`)** có nút: Chọn app / Tải lại / Phóng to 1 ô (Maximize) / Đóng ô.
- **Tùy chỉnh trong Cài đặt iPhone (`prefs/`)**: dùng `PreferenceLoader`, đọc/ghi đúng đường dẫn rootless qua `ROOT_PATH_NS(...)` (`/var/jb/var/mobile/Library/Preferences/com.carsplit.tweak.plist`) và bắn Darwin notification cập nhật ngay lập tức.
- **Multi-scene hosting (`CSSceneHostManager`)**: dùng `FBSceneManager` + `_UIScenePresenter` giữ nhiều app chạy foreground song song (`keepAppsAwake`).

---

## Cấu trúc thư mục

```text
CarSplit/
├── .github/workflows/build.yml   # Build .deb tự động trên macOS runner (dành cho Windows)
├── layout/
│   └── Library/PreferenceLoader/Preferences/CarSplitPrefs.plist
├── prefs/                        # Bundle cài đặt trong app Cài đặt iPhone
│   ├── Makefile
│   ├── CSRootListController.h
│   ├── CSRootListController.m
│   └── Resources/
│       ├── Info.plist
│       └── Root.plist
├── src/
│   ├── CSConfig.h / .m           # Lưu cấu hình, tỉ lệ chia, app từng ô (rootless)
│   ├── CSPrivateHeaders.h        # Khai báo private API FrontBoard / LaunchServices
│   ├── CSLayoutEngine.h / .m     # Toán học tính frame 1–4 ô & splitter hit-target
│   ├── CSSceneHostManager.h / .m # Tạo/quản lý nhiều FBScene song song
│   ├── CSPaneView.h / .m         # Khung từng ô + thanh điều khiển
│   ├── CSAppPickerView.h / .m    # Màn chọn ứng dụng trên CarPlay
│   └── CSContainerViewController.h / .m # Dock layout + kéo splitter + quản lý ô
├── CarSplit.plist                # Filter inject vào com.apple.springboard
├── control                       # Metadata gói Debian (.deb)
├── Makefile                      # Theos rootless (arm64/arm64e, iOS 15+)
└── Tweak.x                       # Hook SpringBoard, gắn UIWindowScene lên CarPlay
```

---

## Cách build từ Windows (không cần máy Mac)

Vì Dopamine trên máy A12+ cần binary `arm64e` (ABI mới của iOS 14+ chỉ link chuẩn bằng `ld64` của Xcode trên macOS), cách nhanh và ổn định nhất trên Windows là **build qua GitHub Actions**:

1. Tạo một repository mới trên GitHub (Private hoặc Public đều được).
2. Trên Windows (PowerShell / Git Bash), đẩy thư mục `CarSplit` lên GitHub:
   ```bash
   git init
   git add .
   git commit -m "Initial CarSplit rootless scaffold"
   git branch -M main
   git remote add origin https://github.com/<ten-cua-ban>/<ten-repo>.git
   git push -u origin main
   ```
3. Vào tab **Actions** trên GitHub → workflow **Build CarSplit (.deb)** sẽ tự chạy trên `macos-15` với Theos + `iPhoneOS16.5.sdk`.
4. Build xong, tải artifact **`CarSplit-rootless-deb`** để lấy file `.deb`.

---

## Cài đặt & Test trên iPhone Dopamine

1. Cài trên Sileo (từ repo mặc định) các phụ thuộc nếu chưa có:
   - `ElleKit` (mặc định có sẵn trên Dopamine)
   - `PreferenceLoader`
   - `OpenSSH` (nếu muốn cài qua terminal từ Windows)
2. Chép file `.deb` vào iPhone (qua AirDrop/Filza/SFTP), hoặc dùng SCP từ Windows:
   ```bash
   scp packages/*.deb mobile@<IP_IPHONE>:/var/mobile/Downloads/
   ```
3. Cài đặt bằng Filza/Sileo hoặc SSH rồi respring:
   ```bash
   sudo dpkg -i /var/mobile/Downloads/com.carsplit.tweak_*.deb
   sbreload
   ```
4. Kết nối CarPlay (hoặc màn hình phụ test), bấm nút nổi **`Split`** ở góc phải trên để mở giao diện chia ô.

---

## Kiểm tra & Debug trên máy thật (rất quan trọng)

Vì các private API của **FrontBoard / SpringBoard** (`FBSceneManager`, `FBSSceneDefinition`, `UIApplicationSceneSpecification`, `_UIScenePresenter`) và định tuyến chạm trên màn hình phụ CarPlay có thể khác nhau nhẹ giữa **iOS 15.x** và **iOS 16.x**:

- Xem log trực tiếp khi SSH vào iPhone (hoặc từ Windows dùng `idevicesyslog` của `libimobiledevice`):
  ```bash
  oslog -p SpringBoard | grep CarSplit
  ```
- Nếu 1 ô hiện thông báo *"Không tạo được FBScene"* hoặc *"thiếu presentationView"*, bạn cần inspect runtime class trên đúng phiên bản iOS máy bạn (bằng **FLEX** / **class-dump**) và chỉnh lại selector tương ứng trong `src/CSSceneHostManager.m` và `src/CSPrivateHeaders.h`.
- Tham khảo thêm cách xử lý orientation, touch forwarding & CarPlay blacklist tại repo mã nguồn mở [EthanArbuckle/carplay-cast](https://github.com/EthanArbuckle/carplay-cast).

## Gợi ý nâng cấp tiếp theo

- **Gắn icon thật lên lưới màn hình chính CarPlay** (hook `DashBoard.framework`) thay vì dùng nút nổi `Split`.
- **Quản lý Audio Focus** để Maps / Vietmap đọc chỉ đường mà không pause YouTube / Spotify.
- **Tối ưu nhiệt độ**: tự giảm độ sáng màn hình iPhone khi chiếu (`dimPhoneScreenWhenActive`) và chỉ giữ scene đang hiển thị.
- **Chế độ RootHide**: nếu sau này chuyển sang `Dopamine2-roothide`, đổi `THEOS_PACKAGE_SCHEME = roothide` và kiểm tra lại đường dẫn bằng `jbroot`.
