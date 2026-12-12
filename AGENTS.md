# AGENTS.md

## Dự án
- **StudyMate**: ứng dụng Flutter ghép nhóm học tập và đặt phòng học trống.
- Nền tảng chạy chính: Chrome (`flutter run -d chrome`).
- Không có backend riêng; dữ liệu người dùng lưu ở SQLite trên trình duyệt, danh mục mẫu đọc từ `mock_api/db.json`.

## Cấu trúc thư mục
- Tổ chức feature-first trong `lib/`:
  - `lib/core/`: theme, hằng số, cấu hình URL, lớp SQLite dùng chung, validator, widget chung.
  - `lib/features/auth/`: đăng ký, đăng nhập, hồ sơ, giờ rảnh, giao diện sáng tối.
  - `lib/features/matching/`: tìm bạn, match score, giờ rảnh chung.
  - `lib/features/group/`: nhóm, lời mời, ghi chú buổi học.
  - `lib/features/notification/`: thông báo.
  - `lib/features/room/`: phòng, đặt phòng, duyệt, check-in.
  - `lib/features/insight/`: gợi ý phòng, dashboard.
- Mỗi module gồm `data/` (model, repository, service), `viewmodels/`, `views/`.
- Chỉ sửa code trong module được giao. Không tự sửa `pubspec.yaml`, `lib/core/`, `web/` khi chưa được cả nhóm đồng ý.

## Quy tắc code
- Kiến trúc **MVVM**: `View -> ViewModel -> Repository -> Service`.
- View không gọi trực tiếp Service hoặc Repository; ViewModel không import widget (`package:flutter/material.dart` hoặc `widgets.dart`).
- View bọc bằng `ListenableBuilder` và dùng `switch` expression để xử lý 3 trạng thái (`isLoading`, `error`, dữ liệu).
- Dùng `provider` chỉ cho trạng thái dùng chung (`AuthViewModel`, `NotificationViewModel`, `ThemeViewModel`).
- Dùng `setState` chỉ cho trạng thái cục bộ trong widget.
- Luôn gọi `dispose()` cho `TextEditingController` và `FocusNode`.
- Ưu tiên `const` cho constructor và widget bất biến.
- Tuân thủ quy chuẩn đặt tên Dart; tên class, biến, hàm bằng tiếng Anh; comment ngắn bằng tiếng Việt cho đoạn logic khó.
- Chạy `dart format .` trước khi commit.

## Mẫu thiết kế
- **Strategy**: giao diện `MatchCriterion` cho từng tiêu chí tính match score.
- **State**: mỗi trạng thái đặt phòng (`PENDING`, `APPROVED`, `CHECKED_IN`, `NO_SHOW`, `REJECTED`, `CANCELLED`) là một lớp quy định hành động hợp lệ.
- **Observer**: `ChangeNotifier` kết hợp `ListenableBuilder`.
- **Repository & DI**: ViewModel nhận Repository qua constructor; `provider` đưa ViewModel vào cây widget.

## Điều hướng
- `BottomNavigationBar`:
  - `STUDENT` (5 mục): Tìm bạn, Nhóm, Phòng, Thông báo, Cá nhân.
  - `MANAGER` (4 mục): Yêu cầu, Phòng, Thống kê, Cá nhân.
- Dùng `Navigator.push` và `Navigator.pop` với `MaterialPageRoute`.
- Truyền dữ liệu qua constructor (`Student`, `Room`, mã nhóm); trả kết quả về màn hình trước bằng `Navigator.pop(context, ketQua)`.

## Dữ liệu
- **SQLite**: chạy trên web qua `sqflite_common_ffi_web` (`databaseFactoryFfiWeb`), bật `PRAGMA foreign_keys = ON`, truy vấn luôn dùng `whereArgs`.
- **HTTP**: chỉ đọc `mock_api/db.json` qua URL cấu hình trong `lib/core/`.
- **Key-value**: `shared_preferences` lưu id người dùng đăng nhập, chế độ sáng/tối, thời điểm đồng bộ gần nhất.
- **Ghi chú buổi học**: đi qua interface `NotesStorage` và conditional import (bản `io` dùng `path_provider` + `dart:io`; bản `web` dùng `shared_preferences`). Không import `dart:io` trực tiếp trong code chạy trên web.

## Bảo mật (bắt buộc)
- Băm mật khẩu bằng SHA-256 kèm salt ngẫu nhiên từng tài khoản (package `crypto`). Không lưu hay log mật khẩu thô.
- Mọi màn hình trừ đăng nhập và đăng ký đều yêu cầu phiên hợp lệ (phiên chỉ lưu id người dùng).
- Kiểm tra phân quyền (`STUDENT`/`MANAGER`, `LEADER`/`MEMBER`) và quyền sở hữu ở cả ViewModel và Repository, không chỉ ẩn nút trên UI.
- Validate ở `Form` và kiểm tra lại ở ViewModel. Không nối chuỗi SQL; luôn dùng `whereArgs`.
- Không hiển thị email bạn học cho đến khi cùng nhóm hoặc đã chấp nhận lời mời.
- Không hard-code khóa bí mật hay mật khẩu thật vào repo. Thông báo lỗi cho người dùng không lộ đường dẫn file hay câu SQL.

## Kiểm thử
- Agent không tự chạy `dart format`, `flutter analyze`, `flutter test`, `flutter run` vì môi trường chậm. Agent chỉ viết code và test, rồi đưa khối lệnh để người dùng tự chạy thủ công cùng kết quả mong đợi; khi người dùng báo kết quả sạch thì mới tick và commit.
- Sửa logic, dữ liệu, ViewModel hoặc Repository: người dùng chạy `dart format .`, `flutter analyze` và `flutter test`.
- Chỉ sửa giao diện thuần: người dùng chạy `dart format .` và `flutter analyze`.
- Test SQLite chạy trong bộ nhớ bằng `sqflite_common_ffi`.

## Git
- Không commit thẳng vào `main`.
- Tạo nhánh theo dạng `feature/<module>-<mo-ta>` (ví dụ: `feature/matching-score`).
- Quy ước commit: `feat(module): ...`, `fix(module): ...`, `test: ...`, `docs: ...`.
- Mỗi việc xong tạo pull request vào `main`; không cần người duyệt, tự merge sau khi đã chạy `flutter analyze` và `flutter test` đạt.

## Cách làm việc của agent
- Đọc `phan-cong.md` đầu mỗi phiên làm việc.
- Xác nhận tên thành viên và module phụ trách của người dùng (bỏ qua nếu đã nêu tên hoặc mã việc).
- Làm thẳng trọn việc được giao theo đúng module; chỉ dừng lại hỏi và chờ đồng ý khi bắt buộc phải sửa file ngoài module (`lib/core/`, `pubspec.yaml`, `web/`).
- Sau khi làm và tự kiểm tra xong, giải thích lại cho người dùng theo đúng 5 mục ở Giai đoạn 2 trong mục 1 của `phan-cong.md`.
- Chỉ tick hoàn thành trong `phan-cong.md` theo đúng quy tắc sau khi người dùng xác nhận.
- Không hard-code khóa bí mật hay mật khẩu.

## Tài liệu tham chiếu
- `phan-cong.md`: danh sách công việc, phụ thuộc và quy tắc tick.
- `docs/PROPOSAL.md`: đặc tả đầy đủ phạm vi, nghiệp vụ, dữ liệu, bảo mật và 19 nội dung đề cương.
- `README.md`: hướng dẫn cài đặt, chạy và thông tin đồ án.
