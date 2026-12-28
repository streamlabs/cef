# Windows x64 CEF distribution signing

The **Sign Windows x64 CEF distribution** workflow is dispatched manually from the repository default branch. It runs when the repository variable `WINDOWS_RELEASE_SIGNING` is `true`. Configure the `windows-release-signing` environment with required reviewers and restrict it to the default branch before enabling the variable. The runner with the `signing` label must have the Logitech signing client configured for the Streamlabs application.

Set `CEF_DIST_PUBLISH_ROLE_ARN` to an AWS role trusted by GitHub Actions OIDC for this repository and its default branch. Grant `s3:PutObject` on signed CEF keys in `streamlabs-cef-dist` and make those keys publicly readable so OBS can download them. The workflow checks for the signed key before requesting a signature and uses a conditional write to prevent overwrites.

Enter the basename and trusted SHA-256 of an existing unsigned archive from `streamlabs-cef-dist`. Use the values pinned by the consuming OBS build. The current archive is `cef_binary_6613_windows_x64_v5.zip`, with SHA-256 `b0bac2a4ad24029e77e43f74add10af147931b5cb10067f2835775a85205ec2f`.

Both the 6613 and 7871 archives have the same nine Windows x64 runtime DLLs used by OBS. The OBS build using CEF 7871 also installs `Release/bootstrap.exe` and `Release/bootstrapc.exe`. The workflow requires the binaries for the corresponding layout and rejects additional Release DLLs or executables. Update the signing list and OBS packaging together when the runtime layout changes.

The workflow stages seven `Release/` DLLs, plus the two bootstrap executables for 7871, for Logitech signing. It preserves `d3dcompiler_47.dll` and `dxil.dll` after verifying their embedded Microsoft signatures. The publish job checks every returned binary for a valid embedded Logitech Inc signature and a matching Windows Authenticode digest against the pinned source binary before overlaying it. All other ZIP entries keep their original paths and contents, including headers, debug files, libraries, and symbols.

After the run succeeds, copy the signed SHA-256 from the job summary into `cef.signedHashes.windows-x64` in OBS. OBS uses the same source basename with `-signed.zip` substituted for `.zip`, such as `cef_binary_6613_windows_x64_v5-signed.zip`. The workflow logs both archive hashes and leaves the unsigned S3 object intact.

When activating the signed 7871 archive, sign every DLL loaded as a CEF bootstrap client with the same leaf certificate as the bootstrap executables and chrome_elf.dll. Compare its primary certificate thumbprint with the value logged by this workflow and smoke-test OBS and OSN browser startup before promoting the pin. The bootstrap checks the certificate thumbprint, so a shared publisher name is insufficient. On certificate rotation, publish the unchanged original ZIP bytes under a new source revision and sign that revision with the new certificate before updating the OBS pin. The old signed key stays immutable.
