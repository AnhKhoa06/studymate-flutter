# Phân công công việc StudyMate

## 1. Cách dùng cho AI agent

Quy trình mỗi việc gồm hai giai đoạn: làm trước, giải thích sau.

### Giai đoạn 1: Làm việc
1. Hỏi người dùng là ai để xác định module (Khoa: Module 1, Khương: Module 2, Huy: Module 3, Lịch: Module 4, Khang: Module 5). Nếu người dùng đã nói tên hoặc mã việc thì bỏ qua bước hỏi.
2. Chọn việc: người dùng nêu mã việc thì làm việc đó. Nếu không, chọn việc chưa tick (`- [ ]`) đầu tiên trong module mà các phụ thuộc đã tick xong. Phụ thuộc chưa xong thì nói rõ và đề xuất việc khác làm được ngay.
3. Tự làm trọn việc: tạo hoặc sửa file, viết test, chạy `flutter pub get` khi cần. Không dừng hỏi từng bước, không đưa code để người dùng tự chép.
4. Không tự chạy `dart format`, `flutter analyze`, `flutter test`, `flutter run` vì môi trường chậm. Agent chỉ viết code và test, rồi đưa cho người dùng khối lệnh để tự chạy thủ công kèm kết quả mong đợi. Khi người dùng báo kết quả sạch thì agent mới tick và commit.
5. Chỉ sửa trong module của người dùng. Phải sửa file ngoài module (lib/core, pubspec.yaml, web/) thì dừng lại, nói rõ lý do và chờ đồng ý.

### Giai đoạn 2: Giải thích sau khi xong
Khi việc đã làm và kiểm tra xong, báo cáo theo đúng thứ tự sau, ngắn gọn:
1. Đã làm gì: một đoạn ngắn và danh sách file đã tạo hoặc sửa.
2. Cách kiểm tra: lệnh đã chạy và kết quả, cách người dùng tự thử trên Chrome.
3. Kiến thức áp dụng: với mỗi nội dung đề cương ghi ở mục "Kiến thức đề cương" của việc, chỉ ra nó nằm ở file nào, dòng hoặc hàm nào, và giải thích ngắn nó làm gì. Mục đích là để người dùng đọc xong trả lời được khi bảo vệ đồ án.
4. Câu hỏi bảo vệ: nêu 2 đến 3 câu giảng viên có thể hỏi về phần vừa làm, kèm đáp án một dòng.
5. Hỏi người dùng đã xem và xác nhận xong chưa, rồi mới tick theo mục 2.

Người dùng yêu cầu giải thích sâu hơn một phần thì đọc lại code đó và giải thích từng đoạn nhỏ. Người dùng muốn tự viết phần nào thì chỉ hướng dẫn phần đó, không làm thay.

## 2. Quy tắc tick
- Khi hoàn thành, đổi `- [ ]` thành `- [x]` và thêm `(xong dd/mm/yyyy, tên)` vào cuối dòng tiêu đề việc.
- Chỉ tick khi thỏa mãn đủ 5 điều kiện: người dùng xác nhận đã xong, app chạy được trên Chrome, `flutter analyze` không có lỗi/cảnh báo, `flutter test` liên quan đều qua, và code đã được commit trên nhánh của mình.
- Tick trong cùng pull request với code của việc đó.
- Không tick hộ người khác; chỉ sửa đúng dòng của việc vừa hoàn thành.

## 3. Ngữ cảnh tóm tắt
- **StudyMate**: ứng dụng Flutter ghép nhóm học tập và đặt phòng học trống, chạy trên Chrome (`flutter run -d chrome`).
- **Kiến trúc**: MVVM (`View -> ViewModel (ChangeNotifier) -> Repository -> Service`), chia thư mục feature-first trong `lib/core/` và `lib/features/`.
- **Giao diện & Trạng thái**: `ListenableBuilder` + `switch` expression cho 3 trạng thái (`isLoading`, `error`, dữ liệu); `provider` cho trạng thái chung, `setState` cho trạng thái cục bộ.
- **Mẫu thiết kế**: Strategy (`MatchCriterion`), State (trạng thái đặt phòng), Observer (`ChangeNotifier`), Repository & DI.
- **Dữ liệu**: SQLite qua `sqflite_common_ffi_web` (9 bảng); `shared_preferences` (phiên, theme, đồng bộ); `NotesStorage` qua conditional import (`dart:io` cho io, `shared_preferences` cho web); HTTP GET từ `mock_api/db.json`.
- **Vai trò & Bảo mật**: `STUDENT`, `MANAGER`, `LEADER`, `MEMBER`; mật khẩu SHA-256 + salt; dùng `whereArgs`; kiểm tra phân quyền ở ViewModel và Repository.
- Chi tiết đầy đủ xem tại `docs/PROPOSAL.md`.

## 4. Thứ tự và phụ thuộc
- **Module 1** cung cấp nền tảng chung (cấu trúc thư mục, SQLite web, phiên đăng nhập, theme, đồng bộ JSON).
- **Nhóm việc làm ngay được**: mỗi module đều có các việc Dart thuần và unit test xếp ở đầu danh sách (đánh dấu **làm ngay được**), giúp các thành viên bắt đầu song song ngay từ ngày đầu mà không cần chờ Module 1 xong hết.

## 5. Danh sách công việc theo module

### Module 1: Nền tảng và bảo mật — Phụ trách: Khoa (Nhóm trưởng)
- [x] M1-01 | Khởi tạo cấu trúc thư mục và cấu hình package (làm ngay được) (xong 12/12/2026, Khoa)
  - Làm gì: Tạo cấu trúc thư mục `lib/core/`, `lib/features/`, khai báo các package cần thiết và thiết lập file web cho SQLite.
  - File chính: `pubspec.yaml`, `lib/core/constants/app_constants.dart`, `web/sqflite_sw.js`, `web/sqlite3.wasm`
  - Kiến thức đề cương: Set up your project
  - Xong khi: Chạy `flutter pub get`, `dart run sqflite_common_ffi_web:setup` và `flutter run -d chrome` mở được app mẫu.
  - Phụ thuộc: không
- [x] M1-02 | Lớp SQLite dùng chung, 9 bảng và index (xong 12/12/2026, Khoa)
  - Làm gì: Xây dựng `DatabaseHelper` khởi tạo `databaseFactoryFfiWeb` trên web, bật `PRAGMA foreign_keys`, tạo 9 bảng và các index theo thiết kế.
  - File chính: `lib/core/database/database_helper.dart`, `test/core/database_helper_test.dart`
  - Kiến thức đề cương: Persist data with SQLite, Choose a database for your Flutter app
  - Xong khi: Chạy test `sqflite_common_ffi` tạo đủ 9 bảng, kiểm tra khóa ngoại hoạt động và chạy được trên Chrome.
  - Phụ thuộc: M1-01
- [x] M1-03 | Dịch vụ lưu key-value bằng shared_preferences (xong 12/12/2026, Khoa)
  - Làm gì: Tạo service lưu và đọc id người dùng đang đăng nhập, chế độ sáng/tối và thời điểm đồng bộ gần nhất.
  - File chính: `lib/core/services/preferences_service.dart`
  - Kiến thức đề cương: Store key-value data on disk
  - Xong khi: Đọc, ghi và xóa được phiên đăng nhập, theme và thời gian đồng bộ trên Chrome.
  - Phụ thuộc: M1-01
- [x] M1-04 | Đồng bộ danh mục phòng và sinh viên mẫu qua HTTP (xong 12/12/2026, Khoa)
  - Làm gì: Gọi HTTP GET tới URL cấu hình đọc `mock_api/db.json`, xử lý lỗi mạng/timeout và lưu vào SQLite (giữ nguyên bản ghi đã có theo id).
  - File chính: `lib/core/constants/api_config.dart`, `lib/core/services/sync_service.dart`, `lib/core/repositories/sync_repository.dart`
  - Kiến thức đề cương: Make HTTP requests
  - Xong khi: Lần đầu mở app tải được dữ liệu mẫu vào SQLite; khi mất mạng vẫn dùng được dữ liệu cũ hoặc báo lỗi kèm nút thử lại.
  - Phụ thuộc: M1-02, M1-03
- [x] M1-05 | Tiện ích băm mật khẩu và validator dùng chung (làm ngay được) (xong 12/12/2026, Khoa)
  - Làm gì: Viết hàm băm SHA-256 kèm salt ngẫu nhiên bằng `crypto` và các validator kiểm tra email, mật khẩu, trường bắt buộc.
  - File chính: `lib/core/utils/password_hasher.dart`, `lib/core/utils/validators.dart`, `test/core/validators_test.dart`
  - Kiến thức đề cương: Build a form with validation
  - Xong khi: Unit test xác minh băm mật khẩu có salt khác nhau và các hàm validator bắt đúng lỗi đầu vào.
  - Phụ thuộc: M1-01
- [x] M1-06 | Theme sáng/tối và ThemeViewModel (xong 12/12/2026, Khoa)
  - Làm gì: Định nghĩa `ThemeData` sáng/tối trong `core` và xây dựng `ThemeViewModel` lưu lựa chọn qua `PreferencesService`.
  - File chính: `lib/core/theme/app_theme.dart`, `lib/features/auth/viewmodels/theme_viewmodel.dart`
  - Kiến thức đề cương: Use ChangeNotifier to update app state, Simple app state management
  - Xong khi: Đổi theme cập nhật toàn app ngay lập tức và giữ nguyên lựa chọn sau khi tải lại trang Chrome.
  - Phụ thuộc: M1-03
- [x] M1-07 | AuthRepository và AuthViewModel (xong 12/12/2026, Khoa)
  - Làm gì: Cài đặt đăng ký, đăng nhập (mật khẩu mặc định `StudyMate@2026` cho tài khoản mẫu), giữ phiên, đăng xuất và kiểm tra phân quyền.
  - File chính: `lib/features/auth/data/auth_repository.dart`, `lib/features/auth/viewmodels/auth_viewmodel.dart`, `test/features/auth/auth_repository_test.dart`
  - Kiến thức đề cương: Use ChangeNotifier to update app state, Simple app state management
  - Xong khi: Đăng nhập đúng tài khoản mẫu/tài khoản mới thành công, sai mật khẩu báo lỗi chung không lộ thông tin.
  - Phụ thuộc: M1-02, M1-04, M1-05
- [x] M1-08 | Màn hình đăng nhập và đăng ký (xong 12/12/2026, Khoa)
  - Làm gì: Xây dựng giao diện Form đăng nhập/đăng ký có nút ẩn/hiện mật khẩu, chuyển focus bằng `FocusNode`, `dispose` controller đầy đủ.
  - File chính: `lib/features/auth/views/login_screen.dart`, `lib/features/auth/views/register_screen.dart`, `test/features/auth/auth_form_test.dart`
  - Kiến thức đề cương: Create and style a text field, Retrieve the value of a text field, Manage focus in text fields, Build a form with validation
  - Xong khi: Widget test kiểm tra validator qua hết và đăng nhập/đăng ký chạy mượt trên Chrome.
  - Phụ thuộc: M1-07
- [x] M1-09 | Khung điều hướng BottomNavigationBar theo vai trò (xong 12/12/2026, Khoa)
  - Làm gì: Tạo màn hình chính phân nhánh 5 tab cho `STUDENT` và 4 tab cho `MANAGER`, kèm kiểm tra phiên hợp lệ.
  - File chính: `lib/core/views/main_shell_screen.dart`
  - Kiến thức đề cương: Navigate to a new screen and back, Layouts in Flutter
  - Xong khi: Đăng nhập bằng `STUDENT` thấy 5 tab, `MANAGER` thấy 4 tab, chuyển tab giữ đúng cấu trúc.
  - Phụ thuộc: M1-06, M1-08
- [x] M1-10 | Màn hình hồ sơ học tập, giờ rảnh theo tuần và chuyển sáng/tối (xong 12/12/2026, Khoa)
  - Làm gì: Hiển thị và cập nhật khoa, lớp, trình độ, mục tiêu, môn học, lưới chọn 5 ca rảnh/ngày và công tắc sáng/tối.
  - File chính: `lib/features/auth/views/profile_screen.dart`, `lib/features/auth/viewmodels/profile_viewmodel.dart`
  - Kiến thức đề cương: Add interactivity to your Flutter app, Use ListenableBuilder to update app UI
  - Xong khi: Sửa hồ sơ và giờ rảnh lưu vào SQLite thành công, công tắc sáng/tối hoạt động đúng.
  - Phụ thuộc: M1-09

### Module 2: Matching — Phụ trách: Khương
- [x] M2-01 | Model bạn học và Strategy MatchCriterion + unit test (làm ngay được) (xong 14/12/2026, Khương)
  - Làm gì: Tạo model `StudentMatch` và 4 lớp cài đặt `MatchCriterion` (môn chung 40, giờ rảnh chung 30, mục tiêu 15, trình độ 15) tính điểm 0–100.
  - File chính: `lib/features/matching/data/models/student_match.dart`, `lib/features/matching/data/match_criterion.dart`, `test/features/matching/match_score_test.dart`
  - Kiến thức đề cương: Set up your project
  - Xong khi: Unit test kiểm tra từng tiêu chí và tổng điểm có trọng số đều qua.
  - Phụ thuộc: không
- [x] M2-02 | Hàm tính giờ rảnh chung của nhóm + unit test (làm ngay được) (xong 14/12/2026, Khương)
  - Làm gì: Viết logic tìm giao các ca rảnh theo ngày trong tuần của danh sách thành viên để tái sử dụng cho nhóm và gợi ý phòng.
  - File chính: `lib/features/matching/data/common_availability_calculator.dart`, `test/features/matching/common_availability_test.dart`
  - Kiến thức đề cương: Set up your project
  - Xong khi: Unit test phủ các trường hợp có ca chung, không có ca chung và danh sách 1 người.
  - Phụ thuộc: không
- [x] M2-03 | MatchingRepository truy vấn bạn học từ SQLite (xong 14/12/2026, Khương)
  - Làm gì: Truy vấn danh sách sinh viên (trừ người dùng hiện tại), môn đang học và giờ rảnh từ SQLite bằng `whereArgs`.
  - File chính: `lib/features/matching/data/matching_repository.dart`
  - Kiến thức đề cương: Persist data with SQLite
  - Xong khi: Lấy đúng dữ liệu sinh viên, không lộ email khi chưa cùng nhóm/chấp nhận lời mời.
  - Phụ thuộc: M1-02, M2-01
- [x] M2-04 | MatchingViewModel tính điểm và lọc bạn học (xong 14/12/2026, Khương)
  - Làm gì: Quản lý 3 trạng thái (`isLoading`, `error`, danh sách), sắp xếp giảm dần theo match score, lọc theo môn học và từ khóa tìm kiếm.
  - File chính: `lib/features/matching/viewmodels/matching_viewmodel.dart`
  - Kiến thức đề cương: Use ChangeNotifier to update app state
  - Xong khi: Gọi tải và lọc danh sách cập nhật đúng thứ tự điểm và thông báo qua `notifyListeners()`.
  - Phụ thuộc: M2-03
- [x] M2-05 | Màn hình danh sách tìm bạn với ListenableBuilder (xong 14/12/2026, Khương)
  - Làm gì: Xây dựng thẻ bạn học bằng `Card`, `Row`, `Column`, `Expanded` và dùng `ListenableBuilder` + `switch` expression vẽ 3 trạng thái.
  - File chính: `lib/features/matching/views/matching_screen.dart`, `lib/features/matching/views/widgets/student_match_card.dart`
  - Kiến thức đề cương: Layouts in Flutter, Use ListenableBuilder to update app UI
  - Xong khi: Hiển thị đúng trạng thái đang tải, lỗi (có nút thử lại) và danh sách thẻ bạn học trên Chrome.
  - Phụ thuộc: M1-09, M2-04
- [x] M2-06 | Thanh tìm kiếm và bộ lọc môn học (xong 14/12/2026, Khương)
  - Làm gì: Thêm ô tìm kiếm dùng `onChanged`, `FocusNode` và chip lọc theo môn học dùng `setState` cục bộ.
  - File chính: `lib/features/matching/views/matching_screen.dart`
  - Kiến thức đề cương: Add interactivity to your Flutter app, Create and style a text field, Handle changes to a text field, Manage focus in text fields
  - Xong khi: Gõ từ khóa hoặc chọn môn lọc ngay danh sách hiển thị mà không bị giật lag.
  - Phụ thuộc: M2-05
- [x] M2-07 | Màn hình chi tiết bạn học và phân tích điểm từng tiêu chí (xong 16/12/2026, Khương)
  - Làm gì: Mở màn hình chi tiết bằng `Navigator.push`, nhận `StudentMatch` qua constructor và hiển thị điểm thành phần của 4 tiêu chí.
  - File chính: `lib/features/matching/views/student_detail_screen.dart`
  - Kiến thức đề cương: Navigate to a new screen and back, Send data to a new screen
  - Xong khi: Bấm vào thẻ bạn học mở đúng chi tiết và nút quay lại hoạt động bình thường.
  - Phụ thuộc: M2-05
- [x] M2-08 | Màn hình chọn bạn trả kết quả về màn hình trước (xong 16/12/2026, Khương)
  - Làm gì: Tạo màn hình chọn bạn học để mời vào nhóm, trả về đối tượng/id bạn đã chọn qua `Navigator.pop(context, ketQua)`.
  - File chính: `lib/features/matching/views/select_student_screen.dart`
  - Kiến thức đề cương: Return data from a screen
  - Xong khi: Chọn một sinh viên và xác nhận trả đúng dữ liệu về màn hình gọi.
  - Phụ thuộc: M2-05

### Module 3: Nhóm và thông báo — Phụ trách: Huy
- [x] M3-01 | Model nhóm học, thông báo và unit test quy tắc nhóm (làm ngay được) (xong 14/12/2026, Huy)
  - Làm gì: Tạo các model `StudyGroup`, `GroupMember`, `AppNotification` và viết unit test kiểm tra quyền `LEADER`/`MEMBER`.
  - File chính: `lib/features/group/data/models/study_group.dart`, `lib/features/notification/data/models/app_notification.dart`, `test/features/group/group_permission_test.dart`
  - Kiến thức đề cương: Set up your project
  - Xong khi: Unit test kiểm tra đúng quyền mời, xóa thành viên và rời nhóm.
  - Phụ thuộc: không
- [x] M3-02 | Giao diện NotesStorage với conditional import io và web (làm ngay được) (xong 14/12/2026, Huy)
  - Làm gì: Định nghĩa interface `NotesStorage`, cài đặt bản `io` (`path_provider` + `dart:io`) và bản `web` (`shared_preferences`), chọn bằng conditional import.
  - File chính: `lib/features/group/data/notes_storage.dart`, `lib/features/group/data/notes_storage_io.dart`, `lib/features/group/data/notes_storage_web.dart`, `test/features/group/notes_storage_test.dart`
  - Kiến thức đề cương: Read and write files, Store key-value data on disk, Choose a database for your Flutter app
  - Xong khi: Chạy test bản `io` đọc/ghi được file `notes/group_<id>.txt` và trên Chrome đọc/ghi được qua `shared_preferences`.
  - Phụ thuộc: không
- [x] M3-03 | GroupRepository thao tác nhóm và lời mời trong SQLite (xong 14/12/2026, Huy)
  - Làm gì: Cài đặt tạo nhóm, mời thành viên, chấp nhận/từ chối lời mời, rời nhóm và trưởng nhóm xóa thành viên (kiểm tra quyền ở Repository).
  - File chính: `lib/features/group/data/group_repository.dart`, `test/features/group/group_repository_test.dart`
  - Kiến thức đề cương: Persist data with SQLite
  - Xong khi: Test `sqflite_common_ffi` xác minh đủ luồng tạo, mời, nhận, từ chối, rời và xóa thành viên.
  - Phụ thuộc: M1-02, M3-01
- [x] M3-04 | NotificationRepository và NotificationViewModel (xong 14/12/2026, Huy)
  - Làm gì: Tạo và truy vấn thông báo (lời mời nhóm, kết quả duyệt phòng, nhắc check-in), đếm số chưa đọc và đánh dấu đã đọc.
  - File chính: `lib/features/notification/data/notification_repository.dart`, `lib/features/notification/viewmodels/notification_viewmodel.dart`
  - Kiến thức đề cương: Persist data with SQLite, Use ChangeNotifier to update app state, Simple app state management
  - Xong khi: Số thông báo chưa đọc cập nhật chính xác khi thêm mới hoặc đánh dấu đã đọc.
  - Phụ thuộc: M1-02, M3-01
- [x] M3-05 | GroupViewModel và quản lý ghi chú buổi học (xong 27/12/2026, Huy)
  - Làm gì: Kết nối `GroupRepository`, `CommonAvailabilityCalculator` và `NotesStorage` để quản lý nhóm, giờ rảnh chung và ghi chú.
  - File chính: `lib/features/group/viewmodels/group_viewmodel.dart`
  - Kiến thức đề cương: Use ChangeNotifier to update app state
  - Xong khi: Tạo nhóm, xử lý lời mời và lưu ghi chú cập nhật trạng thái qua `notifyListeners()`.
  - Phụ thuộc: M2-02, M3-02, M3-03, M3-04
- [x] M3-06 | Màn hình danh sách nhóm và Form tạo nhóm (xong 27/12/2026, Huy)
  - Làm gì: Hiển thị danh sách nhóm và lời mời chờ bằng `ListenableBuilder`, thêm màn hình/dialog tạo nhóm dùng `Form`, `GlobalKey<FormState>` và `TextEditingController`.
  - File chính: `lib/features/group/views/group_list_screen.dart`, `lib/features/group/views/create_group_screen.dart`
  - Kiến thức đề cương: Use ListenableBuilder to update app UI, Build a form with validation, Retrieve the value of a text field
  - Xong khi: Validate tên nhóm rỗng hoạt động, tạo nhóm mới hiện ngay trong danh sách trên Chrome.
  - Phụ thuộc: M1-09, M3-05
- [x] M3-07 | Màn hình chi tiết nhóm, thành viên và giờ rảnh chung (xong 27/12/2026, Huy)
  - Làm gì: Truyền mã nhóm qua constructor, hiển thị thành viên (hiện email khi đã cùng nhóm), giờ rảnh chung và nút mời/xóa theo vai trò `LEADER`/`MEMBER`.
  - File chính: `lib/features/group/views/group_detail_screen.dart`
  - Kiến thức đề cương: Navigate to a new screen and back, Send data to a new screen, Layouts in Flutter
  - Xong khi: `LEADER` mời/xóa được thành viên; `MEMBER` chỉ thấy nút rời nhóm; giờ rảnh chung hiển thị đúng.
  - Phụ thuộc: M2-08, M3-06
- [x] M3-08 | Màn hình ghi chú buổi học (xong 27/12/2026, Huy)
  - Làm gì: Cho phép tạo, xem, sửa, xóa ghi chú của nhóm với `TextFormField`, `TextEditingController` và lưu qua `NotesStorage`.
  - File chính: `lib/features/group/views/group_notes_screen.dart`
  - Kiến thức đề cương: Create and style a text field, Retrieve the value of a text field, Read and write files
  - Xong khi: Lưu, sửa, xóa ghi chú giữ nguyên nội dung sau khi tải lại trang Chrome.
  - Phụ thuộc: M3-07
- [x] M3-09 | Màn hình thông báo và badge số chưa đọc (xong 14/12/2026, Huy)
  - Làm gì: Hiển thị danh sách thông báo theo thời gian và dùng `Stack` gắn số chưa đọc lên biểu tượng tab Thông báo trên `BottomNavigationBar`.
  - File chính: `lib/features/notification/views/notification_screen.dart`
  - Kiến thức đề cương: Layouts in Flutter, Use ListenableBuilder to update app UI
  - Xong khi: Có thông báo mới hiện số trên icon tab, bấm đọc thì số chưa đọc giảm đúng.
  - Phụ thuộc: M1-09, M3-04

### Module 4: Phòng và đặt phòng — Phụ trách: Lịch
- [x] M4-01 | Các lớp trạng thái đặt phòng (State pattern) và unit test (làm ngay được) (xong 15/12/2026, Lịch)
  - Làm gì: Tạo các lớp trạng thái `PENDING`, `APPROVED`, `CHECKED_IN`, `NO_SHOW`, `REJECTED`, `CANCELLED` quy định chuyển trạng thái hợp lệ và khung giờ check-in ±15 phút.
  - File chính: `lib/features/room/data/booking_state.dart`, `test/features/room/booking_state_test.dart`
  - Kiến thức đề cương: Set up your project
  - Xong khi: Unit test kiểm tra mọi chuyển đổi hợp lệ/không hợp lệ và cửa sổ check-in đều qua.
  - Phụ thuộc: không
- [x] M4-02 | RoomRepository quản lý danh sách phòng trong SQLite (xong 15/12/2026, Lịch)
  - Làm gì: Cài đặt lấy danh sách phòng, thiết bị, tìm kiếm phòng, thêm và sửa phòng cho `MANAGER` bằng `whereArgs`.
  - File chính: `lib/features/room/data/room_repository.dart`
  - Kiến thức đề cương: Persist data with SQLite
  - Xong khi: Đọc, thêm và sửa thông tin phòng lưu xuống SQLite chính xác.
  - Phụ thuộc: M1-02
- [x] M4-03 | BookingRepository chống đặt trùng và kiểm tra NO_SHOW + test (xong 15/12/2026, Lịch)
  - Làm gì: Đặt phòng trong SQLite transaction kết hợp unique index một phần chống trùng, hủy, duyệt/từ chối, check-in, tự động chuyển `NO_SHOW` và trừ 10 điểm uy tín.
  - File chính: `lib/features/room/data/booking_repository.dart`, `test/features/room/booking_repository_test.dart`
  - Kiến thức đề cương: Persist data with SQLite
  - Xong khi: Test `sqflite_common_ffi` chứng minh đặt trùng ca bị chặn và quá hạn check-in chuyển `NO_SHOW` đúng.
  - Phụ thuộc: M1-02, M4-01, M4-02
- [x] M4-04 | RoomViewModel và BookingViewModel (xong 15/12/2026, Lịch)
  - Làm gì: Quản lý danh sách phòng, lịch trống theo ngày/ca, khóa nút khi đang đặt, kiểm tra điểm uy tín < 50 và gửi thông báo kết quả.
  - File chính: `lib/features/room/viewmodels/room_viewmodel.dart`, `lib/features/room/viewmodels/booking_viewmodel.dart`
  - Kiến thức đề cương: Use ChangeNotifier to update app state
  - Xong khi: Chặn đặt phòng khi uy tín < 50 hoặc đang xử lý; `MANAGER` duyệt/từ chối cập nhật đúng trạng thái.
  - Phụ thuộc: M3-04, M4-03
- [x] M4-05 | Màn hình danh sách phòng và lịch trống theo ngày/ca (xong 15/12/2026, Lịch)
  - Làm gì: Hiển thị danh sách phòng bằng `ListenableBuilder`, ô tìm kiếm `onChanged` và bộ chọn ngày/ca bằng `setState`.
  - File chính: `lib/features/room/views/room_list_screen.dart`
  - Kiến thức đề cương: Layouts in Flutter, Handle changes to a text field, Add interactivity to your Flutter app, Use ListenableBuilder to update app UI
  - Xong khi: Lọc phòng và xem trạng thái trống/đã đặt theo từng ngày và ca hoạt động chính xác trên Chrome.
  - Phụ thuộc: M1-09, M4-04
- [x] M4-06 | Màn hình chi tiết phòng và chọn ca đặt phòng (xong 15/12/2026, Lịch)
  - Làm gì: Truyền `Room` qua constructor sang màn hình chi tiết, mở màn hình chọn ngày/ca và trả kết quả bằng `Navigator.pop(context, ketQua)` để đặt phòng.
  - File chính: `lib/features/room/views/room_detail_screen.dart`, `lib/features/room/views/select_slot_screen.dart`
  - Kiến thức đề cương: Navigate to a new screen and back, Send data to a new screen, Return data from a screen
  - Xong khi: Chọn ca và xác nhận đặt phòng cho nhóm thành công, không cho bấm đúp.
  - Phụ thuộc: M4-05
- [x] M4-07 | Màn hình lịch tuần đặt phòng của nhóm và check-in (xong 15/12/2026, Lịch)
  - Làm gì: Hiển thị lịch đặt phòng theo tuần, cho phép hủy phòng hợp lệ và bấm check-in khi trong khung ±15 phút.
  - File chính: `lib/features/room/views/weekly_schedule_screen.dart`
  - Kiến thức đề cương: Layouts in Flutter, Add interactivity to your Flutter app
  - Xong khi: Check-in đúng giờ chuyển `CHECKED_IN`; quá hạn tự cập nhật `NO_SHOW` khi mở app/làm mới.
  - Phụ thuộc: M4-06
- [x] M4-08 | Màn hình thêm và sửa phòng cho MANAGER (xong 15/12/2026, Lịch)
  - Làm gì: Xây dựng Form nhập tên phòng, sức chứa, thiết bị có validation, `TextEditingController` và trả phòng vừa lưu về danh sách.
  - File chính: `lib/features/room/views/room_form_screen.dart`
  - Kiến thức đề cương: Build a form with validation, Retrieve the value of a text field, Return data from a screen
  - Xong khi: `MANAGER` thêm/sửa phòng hợp lệ và danh sách phòng cập nhật ngay sau khi đóng form.
  - Phụ thuộc: M4-05
- [x] M4-09 | Màn hình duyệt yêu cầu đặt phòng cho MANAGER (xong 15/12/2026, Lịch)
  - Làm gì: Hiển thị danh sách yêu cầu `PENDING` bằng `ListenableBuilder` và nút Duyệt / Từ chối kiểm tra quyền `MANAGER`.
  - File chính: `lib/features/room/views/booking_approval_screen.dart`
  - Kiến thức đề cương: Use ListenableBuilder to update app UI, Layouts in Flutter
  - Xong khi: `MANAGER` duyệt hoặc từ chối cập nhật trạng thái đặt phòng và sinh thông báo cho nhóm.
  - Phụ thuộc: M1-09, M4-04

### Module 5: Gợi ý và thống kê — Phụ trách: Khang
- [x] M5-01 | Thuật toán chấm điểm gợi ý phòng + unit test (làm ngay được) (xong 15/12/2026, Khang)
  - Làm gì: Viết hàm xếp hạng phòng dựa trên sức chứa phù hợp sĩ số nhóm, thiết bị đáp ứng và độ khớp ca trống với giờ rảnh chung.
  - File chính: `lib/features/insight/data/room_scorer.dart`, `test/features/insight/room_scorer_test.dart`
  - Kiến thức đề cương: Set up your project
  - Xong khi: Unit test kiểm tra đúng thứ tự ưu tiên phòng đủ chỗ, đủ thiết bị và trùng giờ rảnh chung.
  - Phụ thuộc: không
- [x] M5-02 | InsightRepository truy vấn ca trống và thống kê GROUP BY + test (xong 15/12/2026, Khang)
  - Làm gì: Truy vấn phòng trống theo ca và tổng hợp tỷ lệ lấp đầy theo phòng, ca cao điểm, số yêu cầu chờ duyệt bằng SQL `GROUP BY`.
  - File chính: `lib/features/insight/data/insight_repository.dart`, `test/features/insight/insight_repository_test.dart`
  - Kiến thức đề cương: Persist data with SQLite
  - Xong khi: Test `sqflite_common_ffi` xác minh số liệu thống kê khớp với dữ liệu mẫu đặt phòng.
  - Phụ thuộc: M1-02, M4-03, M5-01
- [x] M5-03 | RoomSuggestionViewModel cho nhóm học (xong 15/12/2026, Khang)
  - Làm gì: Lấy giờ rảnh chung của nhóm, kết hợp `InsightRepository` và `RoomScorer` để xuất danh sách phòng gợi ý kèm lý do.
  - File chính: `lib/features/insight/viewmodels/room_suggestion_viewmodel.dart`
  - Kiến thức đề cương: Use ChangeNotifier to update app state
  - Xong khi: Đổi bộ lọc thiết bị hoặc nhóm cập nhật lại danh sách gợi ý qua `notifyListeners()`.
  - Phụ thuộc: M2-02, M5-02
- [x] M5-04 | Màn hình gợi ý phòng cho nhóm (xong 15/12/2026, Khang)
  - Làm gì: Hiển thị danh sách phòng gợi ý theo 3 trạng thái `ListenableBuilder`, cho phép chọn thiết bị lọc cục bộ bằng `setState`.
  - File chính: `lib/features/insight/views/room_suggestion_screen.dart`
  - Kiến thức đề cương: Layouts in Flutter, Add interactivity to your Flutter app, Use ListenableBuilder to update app UI
  - Xong khi: Hiển thị rõ điểm/lý do gợi ý từng phòng và lọc theo thiết bị hoạt động trên Chrome.
  - Phụ thuộc: M1-09, M5-03
- [x] M5-05 | Điều hướng từ gợi ý phòng sang đặt phòng (xong 16/12/2026, Khang)
  - Làm gì: Khi bấm chọn một phòng gợi ý, dùng `Navigator.push` truyền sẵn phòng, ngày và ca sang màn hình đặt phòng của Module 4.
  - File chính: `lib/features/insight/views/room_suggestion_screen.dart`
  - Kiến thức đề cương: Navigate to a new screen and back, Send data to a new screen
  - Xong khi: Mở màn hình đặt phòng đã điền sẵn phòng và ca tương ứng, quay lại bình thường.
  - Phụ thuộc: M4-06, M5-04
- [x] M5-06 | DashboardViewModel cho MANAGER (xong 16/12/2026, Khang)
  - Làm gì: Quản lý dữ liệu thống kê tổng quan (tỷ lệ lấp đầy theo phòng, ca cao điểm, số yêu cầu `PENDING`) với 3 trạng thái.
  - File chính: `lib/features/insight/viewmodels/dashboard_viewmodel.dart`
  - Kiến thức đề cương: Use ChangeNotifier to update app state
  - Xong khi: Tải và làm mới số liệu thống kê chính xác theo dữ liệu SQLite hiện tại.
  - Phụ thuộc: M5-02
- [x] M5-07 | Màn hình Dashboard tổng quan cho MANAGER (xong 16/12/2026, Khang)
  - Làm gì: Xây dựng giao diện Dashboard bằng `ListenableBuilder` hiển thị các thẻ số liệu tổng quan và số yêu cầu chờ duyệt.
  - File chính: `lib/features/insight/views/dashboard_screen.dart`
  - Kiến thức đề cương: Layouts in Flutter, Use ListenableBuilder to update app UI
  - Xong khi: Tab Thống kê của `MANAGER` hiển thị đúng 3 trạng thái và số liệu cập nhật khi làm mới.
  - Phụ thuộc: M1-09, M5-06
- [x] M5-08 | Biểu đồ cột tỷ lệ lấp đầy và ca cao điểm bằng Container (xong 16/12/2026, Khang)
  - Làm gì: Vẽ biểu đồ cột trực quan tỷ lệ lấp đầy theo phòng và phân bố ca cao điểm hoàn toàn bằng widget `Container`, `Row`, `Column`.
  - File chính: `lib/features/insight/views/widgets/occupancy_bar_chart.dart`
  - Kiến thức đề cương: Layouts in Flutter
  - Xong khi: Biểu đồ hiển thị tỷ lệ cột đúng phần trăm, không tràn màn hình trên Chrome.
  - Phụ thuộc: M5-07

## 6. Việc chung của cả nhóm
Nhóm trưởng **Khoa** điều phối các đầu việc sau khi các module hoàn thành phần lớn tính năng:
- Tích hợp toàn luồng giữa 5 module: đăng nhập -> tìm bạn -> lập nhóm -> gợi ý phòng -> đặt phòng -> duyệt -> check-in.
- Rà soát bảo mật theo mục 9 của `docs/PROPOSAL.md` (băm mật khẩu, `whereArgs`, phân quyền ở ViewModel/Repository, ẩn email bạn học).
- Bổ sung unit test, repository test (`sqflite_common_ffi`) và widget test còn thiếu.
- Hoàn thiện `README.md`, báo cáo đồ án, slide thuyết trình và kịch bản demo trên Chrome.

## 7. Xem tiến độ
Khi người dùng nhắn `"báo cáo tiến độ"`, AI agent đếm số lượng `[x]` và `[ ]` theo từng module trên nhánh `main` và in bảng sau trực tiếp vào câu trả lời (không ghi đè vào file):

| Module | Người phụ trách | Xong/Tổng | Phần trăm |
|---|---|---|---|
| 1. Nền tảng và bảo mật | Khoa | ... | ...% |
| 2. Matching | Khương | ... | ...% |
| 3. Nhóm và thông báo | Huy | ... | ...% |
| 4. Phòng và đặt phòng | Lịch | ... | ...% |
| 5. Gợi ý và thống kê | Khang | ... | ...% |
