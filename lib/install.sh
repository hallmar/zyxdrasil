#!/bin/bash
# installs what zyxdrasil needs on a norns (the start screen's K3 runs it from lib/).
# The helper programs are in lib/ already (built for the norns); aubio (onset detection for
# the auto slices) is in lib/aubio/ and goes to /usr/local. The demo samples are downloaded
# into ~/dust/audio/Zyxdrasil.
cd "$(dirname "$0")"

sudo apt update
sudo apt-get install -y --no-install-recommends zip unzip libavcodec-dev libavformat-dev

# the helper programs and their start scripts
chmod +x aubiogo/aubiogo oscconnect/oscconnect oscnotify/oscnotify osccpu/osccpu acrostic/acrostic audiowaveform
chmod +x oscconnect/run.sh oscnotify/run.sh osccpu/run.sh

## install aubio
sudo cp aubio/libaubio.so /usr/local/lib/
sudo ln -sf /usr/local/lib/libaubio.so /usr/local/lib/libaubio.so.5
sudo ln -sf /usr/local/lib/libaubio.so /usr/local/lib/libaubio.so.5.4.8
sudo cp aubio/aubioonset /usr/local/bin/
sudo chmod +x /usr/local/bin/aubioonset
sudo ldconfig

## demo samples (from zxcvbn's data pack), into ~/dust/audio/Zyxdrasil. Files already there are kept.
mkdir -p ~/dust/audio/Zyxdrasil
wget -q -O /tmp/zyxdrasil_samples.tar.gz https://github.com/schollz/zxcvbn/releases/download/assets/zxcvbn_v2.tar.gz
tar -xzf /tmp/zyxdrasil_samples.tar.gz --skip-old-files --strip-components=2 -C ~/dust/audio/Zyxdrasil zxcvbn/samples
rm -f /tmp/zyxdrasil_samples.tar.gz
