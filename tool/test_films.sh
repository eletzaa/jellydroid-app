#!/bin/bash
# Creates short test films for integration_test/player_test.dart
set -e
mkdir -p "$1" && cd "$1"
ff() { ffmpeg -y -loglevel error -nostdin "$@"; }
IN=(-f lavfi -i "testsrc2=size=640x360:rate=24:duration=20" -f lavfi -i "sine=frequency=440:duration=20" -f lavfi -i "sine=frequency=880:duration=20")
H264=(-c:v libx264 -preset ultrafast -pix_fmt yuv420p -g 48)
AAC=(-c:a aac -metadata:s:a:0 language=ger -metadata:s:a:1 language=eng)
ff "${IN[@]}" -map 0 -map 1 -map 2 "${H264[@]}" "${AAC[@]}" -movflags +faststart film.mp4
ff "${IN[@]}" -map 0 -map 1 -map 2 "${H264[@]}" "${AAC[@]}" film.mkv
ff -i film.mp4 -map 0:0 -map 0:1 -c copy -hls_time 4 -hls_playlist_type vod ts.m3u8
ff "${IN[@]}" -map 0 -map 1 -c:v libx265 -preset ultrafast -x265-params log-level=error -pix_fmt yuv420p -g 48 -tag:v hev1 -c:a aac -movflags +frag_keyframe+empty_moov+default_base_moof fragment.mp4
ff -i fragment.mp4 -c copy -tag:v hvc1 -hls_time 4 -hls_playlist_type vod -hls_segment_type fmp4 fmp4.m3u8
ls -la
