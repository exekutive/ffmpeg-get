#!/bin/zsh

: <<'COMMENTBLOCK'

    FFMPEG install script
    http://github.com/exekutive/ffmpeg-get
    11-DEC-2026

    Note:   This script must first be configured to your system in the ff_conf.sh file. It will fail otherwise.
            The options you want in FFMPEG are also set there.

    Requirements:

        *   Toolchain: git, pkg-config, and XCode for Metal acceleration. (or standalone Metal.xctoolchain).
        *   External libraries installed, registered to pkg-config, and environments configured.
        *   Filesystem ownership of install directories.

    FFMPEG info

        archive				: https://ffmpeg.org/releases/
        git repo URL		: https://git.ffmpeg.org/ffmpeg.git
        github mirror		: https://github.com/FFmpeg/FFmpeg/ (no release packages)
        Compile guide		: https://trac.ffmpeg.org/wiki/CompilationGuide
        FAQ					: https://ffmpeg.org/faq.html#Compilation

        Other options may be found by examining ./configure --help

COMMENTBLOCK

source "${0:A:h}/ff_conf.sh"            # import configuration variables
source "${0:A:h}/ff_func.sh"            # import my functions

###############                  Main           #########################

printf "http://github.com/exekutive/ffmpeg-get"
printf "\n\nBegin FFMPEG compile script ...\n"

mkdir -p "${userPath}" "${logdir}"
pushd -q "${userPath}" || exit 1	# store current dir and change to working dir

gitquery        # fetch latest stable release tag
ffcheck         # compare installed version stamp against latest release
gitdownload     # download/update source to latest release tag
ffconfig        # Configure ffmpeg
ffmake          # Make ffmpeg
fftest          # verify ffmpeg built correctly
ffinstall       # install into filesystem and write version stamp

printf "\nDone."
printf "\nDebug logs were recorded to: %s" "${logdir}"
printf "\nList of all enabled external libraries, encoders/decoders, muxers, protocols, filters and hwaccels can be found in config-output.txt\n\n"

popd -q					# change back to starting dir
