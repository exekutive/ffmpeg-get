#!/bin/zsh
# include file for ffmpeg build script

if [[ "$ZSH_EVAL_CONTEXT" != *:file ]]; then
	printf "Do not execute this file.\nYou need to run ffmpeg-get.sh\n"
	exit 1
fi



############### gitquery - Fetches info about latest version, tags etc.

gitquery()
{
	local gitlsout
	local filtered
	 
	printf "\nRepository\t: %s" ${repoURL}
	printf "\n\nFetching latest stable release info ...\n"

	#	Fetch git reference for latest official release tag (major or point release)
	gitlsout=$(GIT_TRACE=1 GIT_CURL_VERBOSE=1 git ls-remote --tags --refs --sort='-version:refname' "${repoURL}" 'refs/tags/n[0-9]*' 2> "${logdir}/gittrace.txt")
	print -r -- "$gitlsout" > "${logdir}/git-output.txt"

	filtered=$(print -r -- "$gitlsout" | grep -E 'refs/tags/n[0-9]+\.[0-9]+(\.[0-9]+)?$')
	read -A relRef <<< "${filtered%%$'\n'*}"

	if [[ -z "${relRef[2]}" ]]; then
		printf "Failed to determine latest release tag.\n"
		exit 1
	fi

	releaseTag=${relRef[2]#refs/tags/}

	{
		printf "\nSelected for comparison:\n"
		printf "Hash\t\t: %s\n" "${relRef[1]}"
		printf "Tag ref\t\t: %s\n" "${relRef[2]}"
		printf "Release tag\t: %s\n" "${releaseTag}"
	} >> "${logdir}/gittrace.txt"

	printf "Latest release\t: %s\n" "${releaseTag/#n/v}"

}



############### ffcheck - Checks installed version stamp in ffInstPath against latest release

ffcheck()
{
	local stamp="${ffInstPath}/.ffmpeg-version"
	local installedVer=""

	if [[ -f "${stamp}" ]]; then
		installedVer=$(< "${stamp}")
	fi

	printf "\nInstalled\t: %s\n" "${${installedVer/#n/v}:-none}"

	if [[ -x "${ffInstPath}/bin/ffmpeg" && "${installedVer}" == "${releaseTag}" ]]; then
		printf "\nFFmpeg %s is already installed in %s. Nothing to do.\n\n" "${releaseTag/#n/v}" "${ffInstPath}"
		exit 0
	fi

	printf "\nUpdate needed: preparing FFmpeg %s ...\n" "${releaseTag/#n/v}"
}



############### gitdownload - Downloads or incrementally updates source code to latest release tag

gitdownload()
{

	if [[ -d "${ffSrcPath}/.git" ]]; then
		printf "\nUpdating source tree to %s ...\n" "${releaseTag/#n/v}"
		git -C "${ffSrcPath}" fetch --depth 1 origin "+refs/tags/${releaseTag}:refs/tags/${releaseTag}" || exit 1
		git -C "${ffSrcPath}" -c advice.detachedHead=false checkout -f "tags/${releaseTag}" || exit 1
		git -C "${ffSrcPath}" gc --prune=all
	else
		printf "\nDownloading release snapshot (%s) ...\n" "${releaseTag/#n/v}"
		git clone --depth 1 --branch "${releaseTag}" --single-branch "${repoURL}" "${ffSrcPath}" || exit 1
	fi
}





############### ffconfig - configure ffmpeg build

ffconfig()
{
	local configresult

	printf "\nChanging to source directory\t: %s\n" ${ffSrcPath}
	cd "${ffSrcPath}" || exit 1

	if [[ -f "${ffSrcPath}/ffbuild/config.mak" ]]; then
		printf "\nCleaning previous build artifacts ...\n"
		make -C "${ffSrcPath}" distclean > "${logdir}/distclean.txt" 2>&1
	fi

	printf "\nConfig options\t:\n"
	printf "\n\t%s" ${ffoptions[@]}
	printf "\n"
	
	printf "\n\nInstall path\t: %s\n" ${ffInstPath}

	printf "\nRunning configure ... "
	./configure --logfile="${logdir}/configlog.txt" --prefix="${ffInstPath}" "${ffoptions[@]}" > "${logdir}/config-output.txt" 2>&1
	configresult=$?

	if [ ${configresult} -eq 0 ] 
	then 
	  printf "Success.\n"
	else 
	  printf "Failed.\nExit code %s\n" ${configresult}
	  exit 1 
	fi

}





############### ffmake - links ffmpeg

ffmake()
{
	local makeresult

	printf "\nRunning Make ... "

	make -j "$(sysctl -n hw.ncpu)" -C "${ffSrcPath}" > "${logdir}/make-output.txt" 2>&1
	makeresult=$?

	if [ ${makeresult} -eq 0 ]
	then
	  printf "Success.\n"
	else
	  printf "Failed.\nExit code %s\n" ${makeresult}
	  exit 1
	fi

	printf "\nBuilding FATE test programs ... "

	make -j "$(sysctl -n hw.ncpu)" -C "${ffSrcPath}" testprogs checkasm >> "${logdir}/make-output.txt" 2>&1
	makeresult=$?

	if [ ${makeresult} -eq 0 ]
	then
	  printf "Success.\n"
	else
	  printf "Failed.\nExit code %s\n" ${makeresult}
	  exit 1
	fi
}








############### fftest - run tests to verify successfull compilation

fftest()
{
	local testresult
	local -x DYLD_LIBRARY_PATH="${ffSrcPath}/libavcodec:${ffSrcPath}/libavdevice:${ffSrcPath}/libavfilter:${ffSrcPath}/libavformat:${ffSrcPath}/libavutil:${ffSrcPath}/libswresample:${ffSrcPath}/libswscale${DYLD_LIBRARY_PATH:+:$DYLD_LIBRARY_PATH}"
	local -x FREI0R_PATH="${FREI0R_PATH:-/opt/homebrew/lib/frei0r-1}"

	printf "\nRunning built-in FATE tests ... "

	make -j "$(sysctl -n hw.ncpu)" -k -C "${ffSrcPath}" fate > "${logdir}/fate.txt" 2>&1
	testresult=$?

	if [ ${testresult} -eq 0 ]
	then
	  printf "Success.\n"
	else
	  printf "Failed.\nExit code %s\n" ${testresult}
	  printf "Failing tests:\n"
	  make -C "${ffSrcPath}" fate-list-failing
	  exit 1
	fi

	# Test Metal compute shader (yadif_videotoolbox)
	printf "\nTesting Metal acceleration ... "
	printf "=== Metal compute shader test ===\n" > "${logdir}/tests-output.txt"
	"${ffSrcPath}/ffmpeg" -hide_banner -v verbose \
		-init_hw_device videotoolbox=vt \
		-filter_hw_device vt \
		-f lavfi -i testsrc2=size=1280x720:rate=30:duration=2 \
		-vf "format=nv12,hwupload,yadif_videotoolbox=mode=send_frame:deint=all,hwdownload,format=nv12" \
		-f null - >> "${logdir}/tests-output.txt" 2>&1
	testresult=$?

	if [ ${testresult} -eq 0 ]
	then
	  printf "Success.\n"
	else
	  printf "Failed.\nExit code %s\n" ${testresult}
	  exit 1
	fi

	# Test Vulkan compute shader (gblur_vulkan via MoltenVK)
	printf "\nTesting Vulkan acceleration ... "
	printf "\n=== Vulkan compute shader test ===\n" >> "${logdir}/tests-output.txt"
	"${ffSrcPath}/ffmpeg" -hide_banner -v verbose \
		-init_hw_device vulkan=vk \
		-filter_hw_device vk \
		-f lavfi -i testsrc2=size=1280x720:rate=30:duration=2 \
		-vf "format=rgba,hwupload,gblur_vulkan=sigma=5,hwdownload,format=rgba" \
		-f null - >> "${logdir}/tests-output.txt" 2>&1
	testresult=$?

	if [ ${testresult} -eq 0 ]
	then
	  printf "Success.\n"
	else
	  printf "Failed.\nExit code %s\n" ${testresult}
	  exit 1
	fi
}




############### install - copies ffmpeg to appropriate dir and preps for shell use

ffinstall()
{
	local exe lib inc

	printf "\n\nEnsuring install directory exists ...\n"
	mkdir -p "${ffInstPath}"

	printf "\nRunning make install ... "
	if make -C "${ffSrcPath}" install > "${logdir}/install-output.txt" 2>&1; then
		if [[ -n "${releaseTag}" ]]; then
			print -r -- "${releaseTag}" > "${ffInstPath}/.ffmpeg-version"
		fi
		printf "Success.\n"
	else
		printf "Failed.\n"
		exit 1
	fi

	printf "\nSymlinking installed files ...\n"  >> "${logdir}/install-output.txt"

	printf "\nSymlinking executables to %s/bin ...\n" "${userPath}"
	mkdir -p "${userPath}/bin"
	for exe in "${ffInstPath}"/bin/*(N); do
		if [[ -f "${exe}" && -x "${exe}" ]]; then
			ln -fsv "${exe}" "${userPath}/bin/${exe:t}"
		fi
	done >> "${logdir}/install-output.txt" 2>&1

	printf "\nSymlinking libraries to %s/lib ...\n" "${userPath}"
	mkdir -p "${userPath}/lib"
	for lib in "${ffInstPath}"/lib/*(N); do
		if [[ -f "${lib}" ]]; then
			ln -fhsv "${lib}" "${userPath}/lib/${lib:t}"
		fi
	done >> "${logdir}/install-output.txt" 2>&1

	printf "\nSymlinking headers to %s/include ...\n" "${userPath}"
	mkdir -p "${userPath}/include"
	for inc in "${ffInstPath}"/include/*(N); do
		if [[ -d "${inc}" || -f "${inc}" ]]; then
			ln -fhsv "${inc}" "${userPath}/include/${inc:t}"
		fi
	done >> "${logdir}/install-output.txt" 2>&1

	printf "\nCleaning up build and test artifacts ... "
	make -C "${ffSrcPath}" distclean 

	printf "\n\nMake sure %s is in your path environment variable, and remember to restart your shell\n\n" "${userPath}/bin"
}



