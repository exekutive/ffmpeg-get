#!/bin/zsh

: <<'COMMENTBLOCK'

    FFMPEG install script
    http://github.com/exekutive/ffmpeg-get
    7-DEC-2026

    Dependencies:

Make sure needed packages are installed and registered to pkg-config
Make sure you have have filesystem ownership of the directories you are installing into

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

pushd "${userPath}"	# store current dir and change to working dir
mkdir -p "${logdir}"

gitquery #										fetch latest stable release tag
# ffcheck #										compare installed version stamp against latest release
# gitdownload #									download/update source to latest release tag
# ffconfig #										Configure ffmpeg
# ffmake #										Make ffmpeg
# ffinstall #										install into filesystem and write version stamp
# fftest #										verify build + install

printf "\n\nDone."
printf "\nDebug logs were recorded to: %s" "${logdir}"
printf "\n\nDon't forget to add %s to your path environment variable, and remember to restart your shell\n\n" "${ffInstPath}/bin"

popd					# change back to starting dir
