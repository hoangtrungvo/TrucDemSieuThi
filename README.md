# Trực Đêm Siêu Thị

Kinh dị pha hài góc nhìn thứ nhất, làm bằng Godot 4.8. Bạn trực ca đêm, phải xếp đầy 7 kệ trống trong khi hai "vị khách" cao hơn cái kệ đang đi tìm bạn.

## Chạy

Mở thư mục bằng Godot 4.8 rồi bấm Play.

## Phím

| Phím | Việc |
|---|---|
| WASD | đi |
| Chuột | nhìn |
| Shift | rón rén |
| Giữ E | xếp hàng |
| R | làm lại |

## Luật

Đi và xếp hàng gây tiếng ồn, ồn thì chúng tìm tới. Thấy bạn là chúng dí, nhưng chạy một lúc thì hụt hơi. Núp sau kệ để cắt tầm nhìn.

## Kiểm tra

    godot --headless --path . --fixed-fps 60 -s tests/play.gd

## Của người khác

- [LimboAI](https://github.com/limbonaut/limboai) 1.1.1, giấy phép MIT (`addons/limboai/LICENSE.md`).
- Model con quái (`models/`) lấy từ một gói asset tải về, **không rõ tác giả và giấy phép**. Đừng dùng lại; nếu là của bạn và muốn gỡ, hãy mở issue.
