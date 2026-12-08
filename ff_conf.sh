#!/bin/zsh
# Configuration file for ffmpeg-get.sh

if [[ "$ZSH_EVAL_CONTEXT" != *:file ]]; then
	printf "Do not execute this file.\nConfiguration file for ffmpeg-get.sh\n"
	exit 1
fi


repoURL="https://git.ffmpeg.org/ffmpeg.git"

# Path vars
userPath="/opt/joe"                     # User's root
ffSrcPath="${userPath}/src/ffmpeg"      # FFMPEG source code
ffInstPath="${userPath}/ffmpeg"         # FFMPEG installation directory
pkgconfPath="${userPath}/pkgcfg"		# install pkg-config .pc files here
logdir="${userPath}/log/ffmpeg"         # debugging logs

ffoptions=(
    # HW/OS options	
    '--arch=aarch64'        # requires Apple Silicon cpu
    '--target-os=darwin'
    '--enable-neon'         # requires Apple Silicon cpu
    '--enable-videotoolbox'
    '--enable-metal'        # requires XCode
    '--enable-vulkan'       # requires moltenVK and vulkan-headers
    
    # toolchain options
    '--pkg-config=pkg-config'
    "--pkgconfigdir=${pkgconfPath}"
    
    # ffmpeg base options
    '--enable-gpl'
    '--enable-shared'
    '--enable-nonfree'
    
    # Find MacOS system libraries
    "--extra-cflags=$(/usr/bin/xml2-config --cflags)"
    "--extra-ldflags=$(/usr/bin/xml2-config --libs) -larchive -Wl,-rpath,/opt/homebrew/lib"
    # Toolchain from Apple XCode SDK for compiling Metal shaders
    "--metalcc=${userPath}/Metal.xctoolchain/usr/metal/current/bin/metal"
    "--metallib=${userPath}/Metal.xctoolchain/usr/metal/current/bin/metallib"
    
    # external libraries:
    '--enable-cairo'
    '--enable-frei0r'
    '--enable-lcms2'
    '--enable-libass'
    '--enable-libbluray'
    '--enable-libcaca'
    '--enable-libcdio'
    '--enable-libdav1d'
    '--enable-libdvdnav'
    '--enable-libdvdread'
    '--enable-libfdk-aac'
    '--enable-libflite'
    '--enable-libfontconfig'
    '--enable-libfreetype'
    '--enable-libmodplug'
    '--enable-libmp3lame'
    '--enable-libopenmpt'
    '--enable-libopus'
    '--enable-libplacebo'
    '--enable-libqrencode'
    '--enable-libquirc'
    '--enable-librsvg'
    '--enable-librubberband'
    '--enable-libsoxr'
    '--enable-libsvtav1'
    '--enable-libtensorflow'
    '--enable-libtesseract'
    '--enable-libtwolame'
    '--enable-libvidstab'
    '--enable-libvmaf'
    '--enable-libvorbis'
    '--enable-libvpx'
    '--enable-libvvenc'
    '--enable-libwebp'
    '--enable-libx264'
    '--enable-libx265'
    '--enable-libxml2'
    '--enable-libzimg'
    '--enable-lv2'
    '--enable-openssl'
    '--enable-whisper'
)
