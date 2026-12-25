// Package resources는 캐릭터와 글꼴을 윈도우 실행 파일 안에 넣는다.
package resources

import "embed"

//go:embed Characters Fonts/Gaegu-Bold.ttf Fonts/Gaegu-OFL.txt
var FS embed.FS

//go:embed icon.png
var Icon []byte
