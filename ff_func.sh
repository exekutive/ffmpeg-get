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
	print -r -- "$gitlsout" > "${logdir}/gitout.txt"

	filtered=$(print -r -- "$gitlsout" | grep -E 'refs/tags/n[0-9]+\.[0-9]+(\.[0-9]+)?$')
	read -A relRef <<< "${filtered%%$'\n'*}"

	if [[ -z "${relRef[2]}" ]]; then
		printf "Failed to determine latest release tag.\n"
		exit 1
	fi

	releaseTag=${relRef[2]#refs/tags/}
	version=${releaseTag#n}

	printf "Hash\t\t: %s\n" ${relRef[1]}
	printf "Tag ref\t\t: %s\n" ${relRef[2]}
	printf "Release tag\t: %s\n" ${releaseTag}
	printf "Version\t\t: %s\n" ${version}

}



############### ffcheck - Checks installed version stamp in ffInstPath against latest release

ffcheck()
{
	local stamp="${ffInstPath}/.ffmpeg-version"
	local installedVer=""

	if [[ -f "${stamp}" ]]; then
		installedVer=$(< "${stamp}")
	fi

	printf "\nInstalled ver\t: %s\n" "${installedVer:-none}"
	printf "Latest ver\t: %s\n" "${version}"

	if [[ -x "${ffInstPath}/bin/ffmpeg" && "${installedVer}" == "${version}" ]]; then
		printf "\nFFmpeg %s is already installed in %s. Nothing to do.\n" "${version}" "${ffInstPath}"
		exit 0
	fi

	printf "\nUpdate needed: preparing FFmpeg %s ...\n" "${version}"
}



############### gitdownload - Downloads or incrementally updates source code to latest release tag

gitdownload()
{

	if [[ -d "${ffSrcPath}/.git" ]]; then
		printf "\nUpdating source tree to %s ...\n" "${releaseTag}"
		git -C "${ffSrcPath}" fetch --depth 1 origin "+refs/tags/${releaseTag}:refs/tags/${releaseTag}" || exit 1
		git -C "${ffSrcPath}" -c advice.detachedHead=false checkout -f "tags/${releaseTag}" || exit 1
		git -C "${ffSrcPath}" gc --prune=all
	else
		printf "\nDownloading release snapshot (%s) ...\n" "${releaseTag}"
		git clone --depth 1 --branch "${releaseTag}" --single-branch "${repoURL}" "${ffSrcPath}" || exit 1
	fi
}





############### ffconfig - configure ffmpeg build

ffconfig()
{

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


	printf "\nRunning Make ... "


	make -j "$(sysctl -n hw.ncpu)" -C "${ffSrcPath}" > "${logdir}/make.txt" 2>&1
	configresult=$?

	if [ ${configresult} -eq 0 ] 
	then 
	  printf "Success.\n" 
	else 
	  printf "Failed.\nExit code %s\n" ${configresult}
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
	if make -C "${ffSrcPath}" install > "${logdir}/inst-output.txt" 2>&1; then
		print -r -- "${version}" > "${ffInstPath}/.ffmpeg-version"
		printf "Success.\n"
	else
		printf "Failed.\n"
		exit 1
	fi

	printf "\nSymlinking executables to %s/bin ...\n" "${userPath}"
	mkdir -p "${userPath}/bin"
	for exe in "${ffInstPath}"/bin/*(N); do
		if [[ -f "${exe}" && -x "${exe}" ]]; then
			ln -fsv "${exe}" "${userPath}/bin/${exe:t}"
		fi
	done >> "${logdir}/inst-output.txt" 2>&1

	printf "\nSymlinking libraries to %s/lib ...\n" "${userPath}"
	mkdir -p "${userPath}/lib"
	for lib in "${ffInstPath}"/lib/*(N); do
		if [[ -f "${lib}" ]]; then
			ln -fhsv "${lib}" "${userPath}/lib/${lib:t}"
		fi
	done >> "${logdir}/inst-output.txt" 2>&1

	printf "\nSymlinking headers to %s/include ...\n" "${userPath}"
	mkdir -p "${userPath}/include"
	for inc in "${ffInstPath}"/include/*(N); do
		if [[ -d "${inc}" || -f "${inc}" ]]; then
			ln -fhsv "${inc}" "${userPath}/include/${inc:t}"
		fi
	done >> "${logdir}/inst-output.txt" 2>&1
}






############### fftest - run tests to verify successfull compilation

fftest()
{
	# 1. Verify compiled-in hwaccels and Metal/Vulkan filters
	# "${ffInstPath}/bin/ffmpeg" -hwaccels
	# "${ffInstPath}/bin/ffmpeg" -filters 2>/dev/null | grep -E "yadif_videotoolbox|scale_vt|_vulkan"

	# 2. Test Metal compute shader (yadif_videotoolbox)
	# "${ffInstPath}/bin/ffmpeg" -v verbose \
	# 	-init_hw_device videotoolbox=vt \
	# 	-filter_hw_device vt \
	# 	-f lavfi -i testsrc2=size=1280x720:rate=30:duration=2 \
	# 	-vf "format=nv12,hwupload,yadif_videotoolbox=mode=send_frame:deint=all,hwdownload,format=nv12" \
	# 	-f null -

	# 3. Test Vulkan compute shader (gblur_vulkan via MoltenVK)
	# "${ffInstPath}/bin/ffmpeg" -v verbose \
	# 	-init_hw_device vulkan=vk \
	# 	-filter_hw_device vk \
	# 	-f lavfi -i testsrc2=size=1280x720:rate=30:duration=2 \
	# 	-vf "format=rgba,hwupload,gblur_vulkan=sigma=5,hwdownload,format=rgba" \
	# 	-f null -

	# 4. Visual output tests (encode MP4s to /tmp for inspection)
	# "${ffInstPath}/bin/ffmpeg" -y -v verbose \
	# 	-init_hw_device videotoolbox=vt \
	# 	-filter_hw_device vt \
	# 	-f lavfi -i testsrc2=size=1280x720:rate=30:duration=2 \
	# 	-vf "format=nv12,hwupload,yadif_videotoolbox=mode=send_frame:deint=all,hwdownload,format=nv12" \
	# 	-pix_fmt yuv420p -c:v h264_videotoolbox /tmp/test_metal.mp4
	# "${ffInstPath}/bin/ffmpeg" -y -v verbose \
	# 	-init_hw_device vulkan=vk \
	# 	-filter_hw_device vk \
	# 	-f lavfi -i testsrc2=size=1280x720:rate=30:duration=2 \
	# 	-vf "format=rgba,hwupload,gblur_vulkan=sigma=5,hwdownload,format=rgba" \
	# 	-pix_fmt yuv420p -c:v h264_videotoolbox /tmp/test_vulkan.mp4
}
