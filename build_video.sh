#!/bin/bash
# Build Astral Age pilot video (60s vertical) from 8 AI stills.
# All visuals and audio are original, made for this entry.
set -euo pipefail
cd "$(dirname "$0")"
A=assets
S1=media-generation-astral-scene1-opening-0-e5cd0716-43a3-4e14-b4a3-8f4a68517ebb.webp
S2=media-generation-astral-scene2-closeup-0-2ecbe322-de72-45fb-808c-ac9257c093bc.webp
S3=media-generation-astral-scene3-observatory-0-893e47c5-bd23-4ac1-8893-dacbfab70482.webp
S4=media-generation-astral-scene4-ritual-0-ef217894-52ab-4b57-9ffc-57cecdfc8396.webp
S5=media-generation-astral-scene5-ship-0-d4b1f95b-62d5-4ab0-b09c-1284c80d9e70.webp
S6=media-generation-astral-scene6-phoenix-0-c7d29462-f689-4e30-a3c6-e87f64f288a3.webp
S7=media-generation-astral-scene7-portal-0-c86cd239-a013-45c7-a26b-8b7c1431cb40.webp
S8=media-generation-astral-scene8-dawn-0-6e534479-a3ce-4f1a-92e4-fd3d1fdd6603.webp
FONT=/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf
FONT2=/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf

# --- 1. Original ambient pad: 4 chords x 15.25s, slow crossfades, echo depth ---
# Cmaj9 -> Am9 -> Fmaj9 -> Gsus (all sine partials, no samples)
mkchord() { # freqs(comma list) dur outfile
  local expr="" f
  IFS=',' read -ra FS <<< "$1"
  for f in "${FS[@]}"; do expr="${expr}+0.22*sin(2*PI*${f}*t)"; done
  expr="${expr#+}"
  ffmpeg -v error -y -f lavfi -i "aevalsrc=${expr}:s=48000:d=$2" -af "lowpass=f=2400,volume=0.9" "$3"
}
mkchord "130.81,164.81,196.00,246.94,293.66" 15.25 /tmp/ch1.wav
mkchord "110.00,130.81,164.81,196.00,246.94" 15.25 /tmp/ch2.wav
mkchord "87.31,110.00,130.81,164.81,196.00" 15.25 /tmp/ch3.wav
mkchord "98.00,130.81,146.83,174.61,220.00" 15.25 /tmp/ch4.wav
# shimmer: quiet high sine pair with slow tremolo
ffmpeg -v error -y -f lavfi -i "aevalsrc=0.05*sin(2*PI*880*t)+0.04*sin(2*PI*1318.5*t):s=48000:d=61" -af "tremolo=f=0.15:d=0.6" /tmp/shimmer.wav
ffmpeg -v error -y -i /tmp/ch1.wav -i /tmp/ch2.wav -i /tmp/ch3.wav -i /tmp/ch4.wav \
  -filter_complex "[0][1]acrossfade=d=2:c1=tri:c2=tri[a];[a][2]acrossfade=d=2:c1=tri:c2=tri[b];[b][3]acrossfade=d=2:c1=tri:c2=tri[m];[m]aecho=0.8:0.7:90|210:0.25|0.15,afade=t=in:st=0:d=3,afade=t=out:st=57:d=4,volume=0.85[pad]" \
  -map "[pad]" /tmp/pad.wav
# gentle pentatonic pluck melody over the pads (melody.py, stdlib only, no samples)
python3 melody.py /tmp/melody.wav
ffmpeg -v error -y -i /tmp/pad.wav -i /tmp/shimmer.wav -i /tmp/melody.wav -filter_complex "[0][1][2]amix=inputs=3:normalize=0,volume=0.9" /tmp/music.wav

# --- 2. Video: 8 scenes, 8.5s each, slow zoom, 1s xfades (first is a 0.7s dip to black) => 61s ---
# CRF 23 (not 20): video.mp4 must stay under GitHub web upload's 25 MB hard cap
# (v1 at CRF 20 was 28.7 MB and the upload was rejected); audio stays 128k AAC.
# Two stages: render each scene's zoompan to its own clip first, then xfade the
# clips together. One ffmpeg with 8 parallel zoompan chains OOMs when the machine
# is busy (sibling jobs ate the RAM and the v2 single-pass encode got SIGKILLed);
# staged rendering peaks far lower with identical visuals. Intermediates are
# CRF 18 / veryfast: they only survive one more encode at CRF 23, so anything
# heavier is wasted time and disk (CRF 12 intermediates ran ~15 min per clip).
mkclip() { # image zoom-expr outfile
  # NOTE: the output -t 8.5 is essential. zoompan emits d=255 frames per input
  # frame and -loop 1 feeds ~212 input frames; without the cap it would render
  # 54k frames (30 min) per clip instead of 255 frames (8.5 s).
  ffmpeg -v error -y -loop 1 -t 8.5 -i "$A/$1" -filter_complex \
    "[0:v]scale=1296:2304,zoompan=z='$2':d=255:s=1080x1920:fps=30,format=yuv420p[v]" \
    -map "[v]" -t 8.5 -c:v libx264 -preset veryfast -crf 18 -pix_fmt yuv420p -an "$3"
}
ZIN="min(1+0.00045*on,1.11)"
ZOUT="max(1.11-0.00045*on,1.0)"
mkclip "$S1" "$ZIN"  /tmp/sc1.mp4
mkclip "$S2" "$ZOUT" /tmp/sc2.mp4
mkclip "$S3" "$ZIN"  /tmp/sc3.mp4
mkclip "$S4" "$ZOUT" /tmp/sc4.mp4
mkclip "$S5" "$ZIN"  /tmp/sc5.mp4
mkclip "$S6" "$ZOUT" /tmp/sc6.mp4
mkclip "$S7" "$ZIN"  /tmp/sc7.mp4
mkclip "$S8" "$ZOUT" /tmp/sc8.mp4
ffmpeg -v error -y \
  -i /tmp/sc1.mp4 -i /tmp/sc2.mp4 -i /tmp/sc3.mp4 -i /tmp/sc4.mp4 \
  -i /tmp/sc5.mp4 -i /tmp/sc6.mp4 -i /tmp/sc7.mp4 -i /tmp/sc8.mp4 \
  -i /tmp/music.wav \
  -filter_complex "\
[0:v][1:v]xfade=transition=fadeblack:duration=0.7:offset=7.5[x1];\
[x1][2:v]xfade=transition=fade:duration=1:offset=15[x2];\
[x2][3:v]xfade=transition=fade:duration=1:offset=22.5[x3];\
[x3][4:v]xfade=transition=fade:duration=1:offset=30[x4];\
[x4][5:v]xfade=transition=fade:duration=1:offset=37.5[x5];\
[x5][6:v]xfade=transition=fade:duration=1:offset=45[x6];\
[x6][7:v]xfade=transition=fade:duration=1:offset=52.5[x7];\
[x7]drawtext=fontfile=$FONT:text='ASTRAL AGE':fontsize=118:fontcolor=white:borderw=2:bordercolor=black@0.6:x=(w-text_w)/2:y=h*0.28:enable='between(t,1,6.5)':alpha='if(lt(t,2),(t-1),if(gt(t,5.5),(6.5-t),1))',\
drawtext=fontfile=$FONT2:text='A NEW AGE SPACE MAGIC FANTASY':fontsize=34:fontcolor=white:borderw=1:bordercolor=black@0.6:x=(w-text_w)/2:y=h*0.28+150:enable='between(t,2,6.5)':alpha='if(lt(t,3),(t-2),if(gt(t,5.5),(6.5-t),1))',\
drawtext=fontfile=$FONT:text='EPISODE ONE':fontsize=72:fontcolor=white:borderw=2:bordercolor=black@0.6:x=(w-text_w)/2:y=h*0.32:enable='between(t,55,60.5)':alpha='if(lt(t,56),(t-55),if(gt(t,59.5),(60.5-t),1))',\
drawtext=fontfile=$FONT2:text='THE STARSEED WAKES':fontsize=40:fontcolor=white:borderw=1:bordercolor=black@0.6:x=(w-text_w)/2:y=h*0.32+100:enable='between(t,55.5,60.5)':alpha='if(lt(t,56.5),(t-55.5),if(gt(t,59.5),(60.5-t),1))'[vout]" \
  -map "[vout]" -map 8:a -c:v libx264 -preset medium -crf 23 -pix_fmt yuv420p \
  -c:a aac -b:a 128k -movflags +faststart -t 61 video.mp4

ffprobe -v error -show_entries format=duration,size -show_entries stream=codec_name,width,height -of default=noprint_wrappers=1 video.mp4
ls -la video.mp4
