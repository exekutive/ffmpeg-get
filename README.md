http://github.com/exekutive/ffmpeg-get

ffmpeg-get is a zsh script that maintains an up-to-date copy of ffmpeg tools on your computer

Features:

* Optimized for MacOS and Apple Silicon
* Configures hardware acceleration for GPU encoding, decoding and filters (VideoToolbox, Metal and Vulkan)
* Allows you to install ffmpeg add-ons that Homebrew doesn't allow. (OCR, transcription, speech synthesis, Cairo graphics, etc.)
* Multi-threaded build process
  
Overview:

1. This script checks the official ffmpeg repository for the latest point release, compares it against your local copy, and downloads the necessary changes. If no local copy exists, it will shallow clone it from the repo. If there are no new changes, it informs you and exits.
2. When there is an update, the script rebuilds ffmpeg.
3. Binaries and shared libraries are symlinked to a user configurable directory (eg /opt/user)
4. A stamp file is kept in the install directory so the script can keep track of your installed version

Usage:

The script is easily adapted to your needs by modifying the ff_conf.sh file:
* Input your own working directories (/opt is recommended).
* Input which options you want ffmpeg compiled with, using the 'ffoptions' variable.

Requires:
* You need some familiarity with the command line environment
* ZSH (bash won't work)
* 3rd party dependencies are your responsibility
* GPU accelerated filters ('--enable-metal' option) require the XCode compiler


More info can be found in the ffmpeg-get.sh header.
