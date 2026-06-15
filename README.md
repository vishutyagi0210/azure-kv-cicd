# Azure Key Vault Sync with GitHub Actions

A beginner-friendly starter kit for automatically syncing GitHub Secrets to Azure Key Vault.

---

## 🤔 What is what? (For absolute beginners)

Think of Azure like a **bank** and your Key Vault like a **safety deposit box**.

| Thing | Simple Explanation | Bank Analogy |
|-------|-------------------|--------------|
| **Your Microsoft Account** | The email/password you use to log into Azure | Your identity at the bank |
| **Subscription ID** | Your account number in Azure | Your bank account number |
| **Service Principal** | A special "robot account" we create so GitHub can access Azure | A special ATM card we give to a robot |
| **AZURE_CREDENTIALS** | The login details of that robot account (JSON format) | The ATM card + PIN |
| **GitHub Secrets** | Encrypted storage in GitHub for passwords | A locked drawer in GitHub |
| **Key Vault** | A secure place in Azure to store secrets | The safety deposit box itself |
| **Our Pipeline** | A robot that copies secrets from GitHub drawer → Azure safety box | The robot carrying the drawer contents to the box |

**What you actually need to do:**
1. Log into Azure (prove you're you)
2. Get your account number (Subscription ID)
3. Create a robot account/ATM card (Service Principal)
4. Copy the robot's login JSON → paste it into GitHub Secrets as `AZURE_CREDENTIALS`
5. Done! GitHub can now talk to Azure.

---

## Overview

This repository contains a GitHub Actions workflow that:

- Reads secrets from GitHub's secure secrets store
- Pushes them to your Azure Key Vault
- Runs **only when YOU click a button** (manual trigger)

## SETUP

Follow these steps in order. Don't skip ahead!

---

### Prerequisites

Before you begin, make sure you have:

1. **Azure CLI installed** — Download from [https://docs.microsoft.com/cli/azure/install-azure-cli](https://docs.microsoft.com/cli/azure/install-azure-cli)
2. **A GitHub account** with a repository where you want to add this workflow
3. **An existing Azure Key Vault** — Create one in the Azure Portal if you don't have one

---

### Step 1: Log in to Azure

Open your terminal (or Azure Cloud Shell) and run:

```bash
az login
```

**What this does:** This command opens your default browser and asks you to sign in to your Microsoft account. Once authenticated, the Azure CLI can execute commands on your behalf.

**Why it matters:** Without logging in, Azure CLI commands will fail with an "unauthenticated" error.

---

### Step 2: Find Your Subscription ID

After logging in, run:

```bash
az account show --query id -o tsv
```

**What this does:** This extracts just the Subscription ID from your account information and outputs it as plain text.

**Why it matters:** Every Azure resource (including your Key Vault) belongs to a subscription. You'll need this ID to give permissions to GitHub.

**Copy this value** — you'll use it in the next step. It looks something like: `12345678-1234-1234-1234-123456789012`

---

### Step 3: Create a Service Principal (Robot Account for GitHub)

⚠️ **Important:** You do NOT put your personal Azure/Microsoft password into GitHub. That would be very unsafe! Instead, we create a special **robot account** (called a Service Principal) that ONLY GitHub Actions will use. Think of it like giving a valet key to a parking attendant — it works, but it's not your main key.

Run this command (replace `<SUB_ID>` with your actual Subscription ID from Step 2):

```bash
az ad sp create-for-rbac \
  --name "github-actions-kv-sync" \
  --role Contributor \
  --scopes /subscriptions/<SUB_ID>
```

**What this does:**

- `--name "github-actions-kv-sync"` — Creates a named service account (you can change this name)
- `--role Contributor` — Gives the robot account permission to manage resources in your subscription
- `--scopes /subscriptions/<SUB_ID>` — Limits those permissions to just this subscription

**Why it matters:** GitHub Actions needs a way to authenticate to Azure securely. This creates credentials specifically for that purpose.

**Expected output:**

```json
{
  "appId": "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee",
  "displayName": "github-actions-kv-sync",
  "password": "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx",
  "tenant": "yyyyyyyy-yyyy-yyyy-yyyy-yyyyyyyyyyyy"
}
```

**Copy that JSON output** — but **DON'T paste it into GitHub yet!** There's an important step first.

---

#### 🎯 What exactly are "Azure credentials"?

That JSON you just copied is your **raw Service Principal**. But GitHub's `azure/login` action expects the keys to have **different names**.

Here's what `az ad sp create-for-rbac` gives you vs what GitHub expects:

| What `az` outputs | What GitHub expects | What it means |
|-------------------|---------------------|---------------|
| `appId` | `clientId` | The "username" for the robot account |
| `password` | `clientSecret` | The "password" for the robot account |
| `tenant` | `tenantId` | The building where your Azure account lives |

**You MUST rename the keys before pasting into GitHub.**

---

#### ✏️ Step 3b: Rename the keys (IMPORTANT!)

Take the JSON from Step 3 and change the key names. Here's the **CORRECT format**:

```json
{
  "clientId": "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee",
  "clientSecret": "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx",
  "tenantId": "yyyyyyyy-yyyy-yyyy-yyyy-yyyyyyyyyyyy",
  "subscriptionId": "zzzzzzzz-zzzz-zzzz-zzzz-zzzzzzzzzzzz"
}
```

**What changed:**
- `appId` → `clientId`
- `password` → `clientSecret`
- `tenant` → `tenantId`
- Added `subscriptionId` (get it from Step 2)

**Common mistake:** Pasting the raw `az` output directly. If you do that, you'll get this error:

```
Error: Not all parameters are provided in 'creds'. Double-check if all keys are defined: 'clientId', 'clientSecret', 'tenantId'
```

✅ **When you paste into GitHub Secrets, it must look like this (all on one line):**

```json
{"clientId":"aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee","clientSecret":"xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx","tenantId":"yyyyyyyy-yyyy-yyyy-yyyy-yyyyyyyyyyyy","subscriptionId":"zzzzzzzz-zzzz-zzzz-zzzz-zzzzzzzzzzzz"}
```

**That's it!** That's your "Azure credentials" for GitHub. 🎉

| Field | Purpose |
|-------|---------|
| `appId` | The "username" for the service principal |
| `password` | The "password" for the service principal (treat this like a real password!) |
| `tenant` | Your Azure Active Directory tenant ID |

**Important:** Do NOT share these credentials or commit them to any repository. They are secrets.

If you want to save them locally for reference, create a file somewhere safe (outside this repo):

```bash
# Create a safe backup location (macOS/Linux)
mkdir -p ~/.azure-credentials
cat > ~/.azure-credentials/sp-credentials.json << 'EOF'
PASTE YOUR JSON HERE
EOF
chmod 600 ~/.azure-credentials/sp-credentials.json
```

---

### Step 5: Add Secrets to GitHub

Now you need to tell GitHub about your Azure credentials and the secrets you want to sync.

1. Go to your GitHub repository
2. Click **Settings** (the gear icon)
3. In the left sidebar, click **Secrets and variables**
4. Click **Actions**

You'll see an empty list of secrets. Let's add them:

---

### Step 6: Create These GitHub Secrets

Click **New repository secret** for each one:

#### 6a. `AZURE_CREDENTIALS`

This tells GitHub how to log in to Azure.

- **Name:** `AZURE_CREDENTIALS`
- **Value:** Paste the entire JSON from Step 3, for example:

```json
{"appId":"aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee","password":"xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx","tenant":"yyyyyyyy-yyyy-yyyy-yyyy-yyyyyyyyyyyy"}
```

Make sure it's all on one line (no line breaks).

#### 6b. `KV_NAME`

Your Key Vault's name.

- **Name:** `KV_NAME`
- **Value:** `my-example-keyvault` (replace with your actual Key Vault name)

#### 6c. `KV_SYNC_ADMIN_PASSWORD`

- **Name:** `KV_SYNC_ADMIN_PASSWORD`
- **Value:** `MySecretPassword123!` (any dummy value for testing)

#### 6d. `KV_SYNC_DB_CONNECTION_STRING`

- **Name:** `KV_SYNC_DB_CONNECTION_STRING`
- **Value:** `Server=tcp:myserver.database.windows.net;Database=mydb;User ID=admin;Password=secret;` (example connection string)

#### 6e. `KV_SYNC_STORAGE_KEY`

- **Name:** `KV_SYNC_STORAGE_KEY`
- **Value:** `abcdefghijklmnopqrstuvwxyz1234567890ABCDEFGHIJKLMNOP` (example storage key)

#### 6f. `KV_SYNC_API_KEY`

- **Name:** `KV_SYNC_API_KEY`
- **Value:** `sk-live-1234567890abcdefghijklmnop` (example API key)

#### 6g. `KV_SYNC_COSMOS_KEY`

- **Name:** `KV_SYNC_COSMOS_KEY`
- **Value:** `CosmosDbAccountKey1234567890abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789==` (example Cosmos DB key)

---

### Step 7: Customize secrets-map.json

Open `secrets-map.json` in this repository and customize it for your needs:

```json
{
  "secrets": [
    {
      "github_secret_name": "KV_SYNC_ADMIN_PASSWORD",
      "kv_secret_name": "admin-password"
    },
    {
      "github_secret_name": "KV_SYNC_DB_CONNECTION_STRING",
      "kv_secret_name": "db-connection-string"
    },
    {
      "github_secret_name": "KV_SYNC_STORAGE_KEY",
      "kv_secret_name": "storage-account-key"
    },
    {
      "github_secret_name": "KV_SYNC_API_KEY",
      "kv_secret_name": "external-api-key"
    },
    {
      "github_secret_name": "KV_SYNC_COSMOS_KEY",
      "kv_secret_name": "cosmos-db-primary-key"
    }
  ]
}
```

**What to change:**

- Update `github_secret_name` to match your GitHub secret names exactly (they are case-sensitive!)
- Update `kv_secret_name` to match how you want secrets named in Azure Key Vault
- Add or remove entries to match your use case

---

## What's Next?

Once you've completed the setup above, you can:

1. **Add the workflow file** to `.github/workflows/` (see the workflow section of this repo)
2. **Push to main** to trigger the sync automatically
3. **Check your Key Vault** in the Azure Portal to confirm secrets appeared
4. **Trigger manually** from the GitHub Actions tab if needed

---

## Troubleshooting

| Problem | Solution |
|---------|----------|
| `az login` fails | Try `az login --use-device-code` for a code-based login |
| Secrets not appearing in Key Vault | Check the Actions workflow logs for errors |
| Permission denied | Make sure your SP has "Key Vault Secrets Officer" role |
| Wrong subscription | Run `az account set --subscription <SUB_ID>` to switch |
| I accidentally put my Microsoft password in GitHub | Don't worry, just delete the `AZURE_CREDENTIALS` secret from GitHub and create a proper Service Principal instead (Step 3). Never use your personal password. |
| `az ad sp create-for-rbac` says I don't have permission | You need to be an **Owner** or **Contributor** on the Azure subscription. Ask your manager or IT admin to run the command for you, or ask them to give you "User Access Administrator" role on the subscription. |
| I don't know my Subscription ID | Run `az account list --output table` to see all subscriptions and pick the right one |
| The workflow fails with "bad credentials" | Make sure you copied the **entire JSON** from Step 3 and pasted it into GitHub Secrets as `AZURE_CREDENTIALS` (all on one line, no line breaks) |

---

## Security Notes

- Never commit `.env` files or actual credentials to the repository
- Rotate your Service Principal password regularly
- Use the principle of least privilege — grant only the permissions you need
- Consider using Azure Privileged Identity Management for production SPs

## 🚀 How to Trigger the Pipeline

Follow these steps to manually trigger the GitHub Actions workflow that syncs your secrets to Azure Key Vault:

- **Step 1:** Push all files to GitHub (`git add .`, `git commit -m "..."`, `git push origin main`)
- **Step 2:** Go to your GitHub repo in the browser
- **Step 3:** Click the **Actions** tab
- **Step 4:** Find the workflow named "Sync Secrets from GitHub to Azure Key Vault" on the left sidebar
- **Step 5:** Click **Run workflow** dropdown
- **Step 6:** Fill in the `keyvault_name` input (optional, leave blank to use `KV_NAME` secret) OR just leave it empty if you already set `KV_NAME` in GitHub Secrets
- **Step 7:** Click the green **Run workflow** button
- **Step 8:** Wait ~1 minute and watch the steps turn green
- **Step 9:** Click on the workflow run to see detailed output

## ➕ How to Add a New Secret

Need to sync a new secret to Azure Key Vault? Here's how to do it:

- **Step 1:** Add the new secret value to GitHub Secrets (Settings → Secrets → Actions → New repository secret). Use a descriptive name like `KV_SYNC_NEW_SECRET_NAME`
- **Step 2:** Open `secrets-map.json` in your code editor
- **Step 3:** Add a new entry to the `secrets` array: `{ "github_secret_name": "KV_SYNC_NEW_SECRET_NAME", "kv_secret_name": "new-secret-name" }`
- **Step 4:** Save the file, commit, and push
- **Step 5:** Run the workflow again from the Actions tab

**Note:** The new secret will be pushed to Key Vault without touching the old ones!

## ✅ How to Verify Secrets Are in Key Vault

After running the workflow, verify that your secrets made it safely to Azure Key Vault:

- **Step 1:** Open Azure Portal → Key Vaults → your vault → Secrets
- **Step 2:** Alternatively, use Azure CLI locally:
  
  ```bash
  az keyvault secret list --vault-name YOUR-KV-NAME --output table
  ```

- **Step 3:** Read a specific secret:
  
  ```bash
  az keyvault secret show --vault-name YOUR-KV-NAME --name admin-password --query value -o tsv
  ```

## 🧹 Cleanup & Security Best Practices

Keep your Azure setup secure and clean:

- **Delete the Service Principal** if you are just testing: `az ad sp delete --id <clientId>`
- **Rotate your secrets periodically** to minimize risk if they are ever compromised
- **Do NOT share your `AZURE_CREDENTIALS` JSON** with anyone — treat it like a password
- **Remove GitHub secrets** when they are no longer needed to keep your repository secure