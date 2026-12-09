# TestFlight builds with GitHub Actions

The workflow in `workflows/testflight.yml` archives journi Fit on a GitHub macOS runner,
signs it with cloud-managed signing, and uploads it to TestFlight.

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
