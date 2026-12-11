# TestFlight builds with GitHub Actions

The workflow in `workflows/testflight.yml` archives journipod Fit on your own Mac
(a GitHub self-hosted runner), signs it with cloud-managed signing, and uploads it to TestFlight.
The Mac must be on and awake, with the runner running.

## One-time setup

1. In App Store Connect, open **Users and Access > Integrations > App Store Connect API**.
2. Create a **Team key** with the **Admin** role. Admin is needed so Xcode can make the
   distribution certificate and profiles in the cloud.
3. Download the `.p8` file (you can only download it once). Note the **Key ID** and the **Issuer ID**.
4. In GitHub, open the repo's **Settings > Secrets and variables > Actions** and add three
   repository secrets:

   | Secret | Value |
   | --- | --- |
   | `ASC_KEY_ID` | The Key ID |
   | `ASC_ISSUER_ID` | The Issuer ID |
   | `ASC_KEY_P8` | The whole text of the `.p8` file, including the BEGIN and END lines |

## Set up your Mac as the runner

1. In GitHub, open **Settings > Actions > Runners > New self-hosted runner**. Pick **macOS** and **ARM64**.
2. In Terminal, run the commands GitHub shows, one by one. Put the runner in `~/actions-runner`,
   outside the app's folder. Press Return to accept the default name and labels.
3. Make it start on its own when you log in:

   ```bash
   cd ~/actions-runner && ./svc.sh install && ./svc.sh start
   ```

4. The runner shows as **Idle** on the Runners page.

Safety: the repo is public. The workflow only starts from "Run workflow" or a tag, which only you
can do, so pull requests from other people never run code on your Mac.

## Running it

- **Manual:** Actions tab > **TestFlight** > **Run workflow**. Leave the build number empty to
  use `100 + run number`, or type one.
- **Tag:** push a tag that starts with `v`, for example `git tag v1.0-101 && git push origin v1.0-101`.

The build appears in App Store Connect after Apple finishes processing, usually 10 to 30 minutes.

## Things to know

- The runner builds what is on GitHub, not your Mac. Commit and push changes first.
- The version (for example 1.0) comes from `MARKETING_VERSION` in the project.
  Each upload needs a higher build number than the last one for that version.
- If you changed any `@Model`, deploy the CloudKit schema to Production in the
  CloudKit Console before testers install the build.
