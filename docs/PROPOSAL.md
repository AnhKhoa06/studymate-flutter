# StudyMate: ứng dụng Flutter ghép nhóm học tập và đặt phòng học trống

Đồ án cuối kỳ môn Flutter. Nhóm: Lê Anh Khoa (nhóm trưởng), Huỳnh Ngọc Khương, Trần Ngọc Huy, Bùi Hoàng Lịch, Huỳnh Ngọc Khang. Tháng 12 năm 2026.

## 1. Bài toán

Sinh viên tìm bạn học và phòng trống qua Zalo, Facebook hoặc hỏi trực tiếp. Cách này tốn thời gian, dễ đặt trùng phòng, khó chốt giờ vì mỗi người rảnh một khung, và phòng đặt rồi thường không ai đến.

StudyMate gom các việc đó vào một luồng: tìm bạn phù hợp, lập nhóm, xem giờ rảnh chung, nhận gợi ý phòng, đặt phòng, check-in.

Đề tài lấy từ đề cương StudyMate của môn Phát triển phần mềm hướng đối tượng (bản web Spring Boot), thu gọn cho hợp phạm vi môn Flutter.

## 2. Phạm vi

- Chạy độc lập trên một máy, không có máy chủ riêng. Dữ liệu không đồng bộ giữa nhiều máy. Demo bằng nhiều tài khoản mẫu trên cùng một trình duyệt.
- Dữ liệu người dùng tạo ra lưu trong SQLite. Danh mục phòng và sinh viên mẫu tải qua HTTP từ file `mock_api/db.json` trong repo.
- Nền tảng chạy: Chrome (`flutter run -d chrome`). Không build Android hay Windows trong phạm vi đồ án.
- Không làm: chat realtime, email, QR, trợ lý AI, nhắc lịch chạy nền, ghép nhiều nhóm vào phòng lớn, vai trò ADMIN.

## 3. Vai trò

- STUDENT: hồ sơ, tìm bạn, lập và tham gia nhóm, ghi chú buổi học, đặt và hủy phòng cho nhóm, check-in.
- MANAGER: thêm và sửa phòng, duyệt hoặc từ chối đặt phòng, xem thống kê.
- Trong nhóm học: LEADER (mời, xóa thành viên, đặt phòng) và MEMBER.

## 4. Chức năng

Bắt buộc:

1. Tài khoản và hồ sơ: đăng ký, đăng nhập, giữ phiên, hồ sơ học tập (khoa, lớp, trình độ, mục tiêu, môn đang học), giờ rảnh theo tuần.
2. Tìm bạn và match score: danh sách xếp theo điểm 0 đến 100, lọc theo môn, chi tiết điểm từng tiêu chí.
3. Nhóm học: tạo nhóm, mời, nhận hoặc từ chối lời mời, rời nhóm, trưởng nhóm xóa thành viên, xem giờ rảnh chung.
4. Phòng và đặt phòng: danh sách phòng, lịch trống theo ngày và ca, đặt, hủy, chống đặt trùng, lịch tuần. MANAGER thêm, sửa phòng, duyệt hoặc từ chối.
5. Gợi ý phòng: xếp hạng theo sức chứa, thiết bị, ca trống trùng giờ rảnh chung.
6. Thông báo trong ứng dụng: lời mời, kết quả duyệt, nhắc check-in, số chưa đọc.
7. Ghi chú buổi học của nhóm: tạo, xem, sửa, xóa (xem mục 8.2 về cách lưu).

Nâng cao (làm sau khi xong mức bắt buộc):

8. Check-in và điểm uy tín.
9. Dashboard cho MANAGER: tỷ lệ lấp đầy theo phòng, ca cao điểm, số yêu cầu chờ duyệt. Cột biểu đồ vẽ bằng Container.
10. Giao diện sáng và tối, lưu lựa chọn.

### 4.1 Match score

Tổng có trọng số của bốn tiêu chí (giá trị ban đầu, nhóm chỉnh khi thử dữ liệu mẫu):

| Tiêu chí | Trọng số | Cách tính (0 đến 100) |
|---|---|---|
| Môn học chung | 40 | Số môn trùng chia số môn của người có ít môn hơn |
| Giờ rảnh chung | 30 | Số ca trùng chia số ca của người có ít ca hơn |
| Mục tiêu học tập | 15 | Cùng mục tiêu 100, khác 0 (ôn thi, làm bài tập nhóm, nâng cao kiến thức) |
| Trình độ | 15 | Cùng mức 100, lệch một mức 50, lệch hai mức 0 (cơ bản, trung bình, nâng cao) |

### 4.2 Ca học và vòng đời đặt phòng

5 ca mỗi ngày: 07:00-09:00, 09:00-11:00, 13:00-15:00, 15:00-17:00, 18:00-20:00. Giờ rảnh và đặt phòng đều tính theo ca.

Trạng thái đặt phòng:

- PENDING chuyển được sang APPROVED, REJECTED, CANCELLED.
- APPROVED chuyển được sang CHECKED_IN, NO_SHOW, CANCELLED.
- CHECKED_IN, NO_SHOW, REJECTED, CANCELLED là trạng thái cuối.

Check-in mở từ 15 phút trước đến 15 phút sau giờ bắt đầu ca. Quá hạn thì NO_SHOW, kiểm tra mỗi lần mở app hoặc làm mới. Điểm uy tín bắt đầu 100, trừ 10 mỗi lần NO_SHOW, dưới 50 thì tạm không đặt được phòng.

## 5. Công nghệ

| Thành phần | Công nghệ |
|---|---|
| Ngôn ngữ, framework | Dart, Flutter (ghi số phiên bản vào README) |
| Nền tảng | Chrome |
| Trạng thái | setState (cục bộ), ChangeNotifier + ListenableBuilder (ViewModel), provider (dùng chung) |
| Điều hướng | Navigator, MaterialPageRoute |
| HTTP | http |
| SQLite | sqflite, path, sqflite_common_ffi_web (chạy SQLite trên web) |
| Key-value | shared_preferences |
| File | path_provider, dart:io (bản io), xem mục 8.2 |
| Tiện ích | intl, crypto |
| Kiểm thử | flutter_test, sqflite_common_ffi |
| Mã nguồn | Git, GitHub, pull request |
| Công cụ AI | Antigravity (extension trong VS Code) |

## 6. Kiến trúc

MVVM theo đề cương. Luồng một chiều: View (widget) -> ViewModel (ChangeNotifier) -> Repository -> Service (SQLite, HTTP, shared_preferences, file). View không gọi Service.

Mỗi ViewModel có `isLoading`, `error`, dữ liệu. View bọc giao diện trong ListenableBuilder và dùng switch expression để vẽ ba trạng thái.

Cấu trúc `lib/` theo module (feature-first), mỗi module có `data` (model, repository, service), `viewmodels`, `views`:

- `core`: theme, hằng số, cấu hình URL, lớp SQLite dùng chung, validator, widget chung.
- `features/auth`: đăng ký, đăng nhập, hồ sơ, giờ rảnh, giao diện sáng tối.
- `features/matching`: tìm bạn, match score, giờ rảnh chung.
- `features/group`: nhóm, lời mời, ghi chú buổi học.
- `features/notification`: thông báo.
- `features/room`: phòng, đặt phòng, duyệt, check-in.
- `features/insight`: gợi ý phòng, dashboard.

Mẫu thiết kế:

- Strategy: mỗi tiêu chí match score là một lớp cài đặt `MatchCriterion`.
- State: mỗi trạng thái đặt phòng là một lớp, quy định hành động hợp lệ.
- Observer: ChangeNotifier.
- Repository và Dependency Injection: ViewModel nhận Repository qua constructor, provider đưa vào cây widget.

## 7. Điều hướng

Sinh viên có BottomNavigationBar 5 mục: Tìm bạn, Nhóm, Phòng, Thông báo, Cá nhân. MANAGER có: Yêu cầu, Phòng, Thống kê, Cá nhân.

Màn hình con mở bằng `Navigator.push`, đóng bằng `Navigator.pop`. Dữ liệu truyền qua constructor (Student, Room, mã nhóm). Màn hình chọn bạn, chọn ca, thêm phòng trả kết quả bằng `Navigator.pop(context, kết quả)`.

## 8. Dữ liệu

### 8.1 SQLite (9 bảng)

`users`, `user_subjects`, `availabilities`, `rooms`, `room_equipment`, `study_groups`, `group_members`, `bookings`, `notifications`.

- Chuẩn hóa dạng 3, có khóa ngoại (bật `PRAGMA foreign_keys`), UNIQUE, NOT NULL. Tên bảng và cột snake_case, bảng số nhiều.
- Index: `users.email`, `bookings (room_id, booking_date, slot)`, `group_members.user_id`.
- Chống đặt trùng: kiểm tra và chèn trong một transaction, cộng unique index một phần trên `(room_id, booking_date, slot)` cho trạng thái PENDING, APPROVED, CHECKED_IN. Khóa nút đặt phòng khi đang xử lý.
- Thống kê dùng GROUP BY. Đổi schema qua version và `onUpgrade`.
- Trên Chrome, SQLite chạy bằng WebAssembly, dữ liệu nằm trong IndexedDB của trình duyệt. Xóa dữ liệu duyệt web là mất dữ liệu, nên demo dùng cùng một profile Chrome.

Thiết lập một lần cho web:

```
dart run sqflite_common_ffi_web:setup
```

Lệnh này sinh `sqflite_sw.js` và `sqlite3.wasm` trong `web/`. Commit hai file này vào repo. Trong code khởi tạo database bằng `databaseFactoryFfiWeb`.

### 8.2 Các nơi lưu

| Nơi lưu | Dữ liệu |
|---|---|
| SQLite | Người dùng, nhóm, phòng, đặt phòng, thông báo |
| shared_preferences | Id người dùng đang đăng nhập, chế độ sáng hoặc tối, thời điểm đồng bộ gần nhất |
| File văn bản | Ghi chú buổi học `notes/group_<id>.txt` |
| HTTP (chỉ đọc) | Phòng và sinh viên mẫu từ `mock_api/db.json` |

Ghi chú buổi học đi qua interface `NotesStorage` với hai cài đặt, chọn bằng conditional import:

- Bản io (Android, Windows, test trên máy tính): `path_provider` lấy thư mục tài liệu, `dart:io` đọc và ghi `notes/group_<id>.txt`.
- Bản web (Chrome): `dart:io` không ghi file thật được, nên lưu nội dung vào `shared_preferences` với khóa `notes_group_<id>`.

Cách này giữ code đọc ghi file đúng như bài "Read and write files" trong repo, và chạy được trên Chrome.

### 8.3 Đồng bộ danh mục qua HTTP

`mock_api/db.json` có hai danh sách: `rooms` và `students`. Ở lần chạy đầu và khi kéo để làm mới, app gọi GET tới URL cấu hình trong `lib/core` (raw URL của GitHub), ghi vào SQLite, bản ghi đã có theo id thì giữ nguyên. Mất mạng thì dùng dữ liệu đã lưu. Chưa có dữ liệu thì hiện trạng thái lỗi kèm nút thử lại. Repo phải để Public.

Tài khoản mẫu không có mật khẩu trong JSON. App gán mật khẩu mặc định `StudyMate@2026` (chỉ để demo, ghi trong README), băm rồi mới lưu.

## 9. Bảo mật

- Mật khẩu băm SHA-256 kèm salt ngẫu nhiên từng tài khoản (package crypto). Không lưu hay log mật khẩu thô.
- Mọi màn hình trừ đăng nhập và đăng ký cần phiên hợp lệ. Phiên chỉ lưu id người dùng.
- Phân quyền theo vai trò và quyền sở hữu ở ViewModel và Repository, không chỉ ẩn nút.
- Validator ở Form và kiểm tra lại ở ViewModel. Truy vấn SQLite dùng `whereArgs`, không nối chuỗi SQL.
- Không hiện email bạn học cho đến khi cùng nhóm hoặc chấp nhận lời mời.
- Không đưa mật khẩu thật hay khóa bí mật vào repo.
- Lỗi hiển thị cho người dùng không lộ đường dẫn file hay câu SQL.

## 10. Kiểm thử

- Unit test: từng tiêu chí và tổng match score, giờ rảnh chung, gợi ý phòng, chuyển trạng thái đặt phòng.
- Test Repository bằng `sqflite_common_ffi` (SQLite trong bộ nhớ): chống đặt trùng, thống kê, khóa ngoại.
- Widget test: validator form đăng nhập, đăng ký; màn hình danh sách ở ba trạng thái.
- Trước khi tạo pull request: `flutter analyze` và `flutter test`.

## 11. Nội dung đề cương và nơi áp dụng

Phần 1: cơ bản

| Nội dung | Áp dụng |
|---|---|
| Layouts in Flutter | Thẻ bạn học (Card, Row, Column, Expanded), lưới ca rảnh bằng GridView, Stack gắn số thông báo lên biểu tượng |
| Add interactivity to your Flutter app | StatefulWidget và setState: tích chọn ca rảnh, chọn ngày và ca, bộ lọc môn |
| Create and style a text field | TextFormField có InputDecoration: email, mật khẩu (nút ẩn hiện), ô tìm kiếm |
| Retrieve the value of a text field | TextEditingController ở đăng ký, tạo nhóm, thêm phòng, gọi dispose |
| Handle changes to a text field | onChanged: lọc danh sách bạn và phòng khi gõ |
| Manage focus in text fields | FocusNode: focus ô tìm kiếm, Next sang ô mật khẩu, về ô lỗi đầu tiên |
| Build a form with validation | Form, GlobalKey&lt;FormState&gt;, validator: đăng ký, hồ sơ, tạo nhóm, thêm phòng |
| Navigate to a new screen and back | Navigator.push và pop giữa danh sách và chi tiết |
| Send data to a new screen | Truyền Student, Room, mã nhóm qua constructor |
| Return data from a screen | Navigator.pop(context, kết quả) ở màn hình chọn bạn, chọn ca, thêm phòng |

Phần 2: nâng cao

| Nội dung | Áp dụng |
|---|---|
| Set up your project | flutter create, flutter pub add, chia thư mục theo module |
| Make HTTP requests | http GET tải rooms và students, xử lý mã trạng thái, lỗi mạng, timeout |
| Use ChangeNotifier to update app state | Mỗi ViewModel kế thừa ChangeNotifier, gọi notifyListeners() |
| Use ListenableBuilder to update app UI | View dùng ListenableBuilder và switch expression cho ba trạng thái |
| Simple app state management | provider cho AuthViewModel, NotificationViewModel, ThemeViewModel |
| Choose a database for your Flutter app | Mục 8: SQLite cho dữ liệu quan hệ, shared_preferences cho cài đặt, file cho ghi chú |
| Store key-value data on disk | shared_preferences: phiên đăng nhập, chế độ sáng tối, thời điểm đồng bộ |
| Read and write files | NotesStorage bản io: path_provider và dart:io (bản web dùng shared_preferences) |
| Persist data with SQLite | sqflite: tạo bảng, CRUD, transaction, index |

## 12. Phân công

| Module | Nội dung | Phụ trách |
|---|---|---|
| 1. Nền tảng và bảo mật | Khung dự án, theme, điều hướng, lớp SQLite (kể cả bản web), đồng bộ JSON, đăng ký, đăng nhập, phân quyền, hồ sơ, giờ rảnh, giao diện sáng tối | Khoa |
| 2. Matching | Tìm bạn, match score (Strategy), giờ rảnh chung | Khương |
| 3. Nhóm và thông báo | Nhóm, lời mời, thông báo, ghi chú buổi học (NotesStorage) | Huy |
| 4. Phòng và đặt phòng | Phòng, đặt và hủy, chống trùng, duyệt, lịch tuần, check-in, NO_SHOW | Lịch |
| 5. Gợi ý và thống kê | Gợi ý phòng, dashboard | Khang |

Chi tiết từng việc và ô tick nằm trong `phan-cong.md`. Quy ước kỹ thuật nằm trong `AGENTS.md`. Mỗi người làm trên nhánh riêng, chạy `flutter analyze` và `flutter test` rồi mở pull request. Ô tick chỉ tính khi pull request đã merge vào main.

## 13. Kết quả mong đợi

- Ứng dụng chạy được trên Chrome với dữ liệu mẫu, demo trọn luồng từ đăng nhập, tìm bạn, lập nhóm, đặt phòng, duyệt đến check-in.
- Không đặt trùng phòng, kể cả khi bấm hai lần hoặc hai tài khoản đặt cùng một ca.
- Dùng đủ 19 nội dung đề cương, đối chiếu ở mục 11.
- Có unit test và test Repository, `flutter analyze` sạch.
