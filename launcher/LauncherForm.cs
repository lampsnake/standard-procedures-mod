using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace SPMod
{
    public sealed class LauncherForm : Form
    {
        private const string GameExeName = "Standard_Procedures.exe";

        private readonly string gameDir;
        private readonly string manifestUrl;
        private readonly bool noLaunch;

        private readonly Label statusLabel;
        private readonly ProgressBar progressBar;
        private readonly Label versionLabel;
        private readonly Button playButton;
        private readonly Button updateButton;
        private readonly Button closeButton;

        private UpdateResult availableUpdate;
        private bool checking;
        private bool installing;

        public LauncherForm(string gameDir, string manifestUrl, bool noLaunch)
        {
            this.gameDir = Path.GetFullPath(gameDir);
            this.manifestUrl = manifestUrl;
            this.noLaunch = noLaunch;

            Text = "Standard Procedures — лаунчер мода";
            ClientSize = new Size(500, 236);
            FormBorderStyle = FormBorderStyle.FixedSingle;
            MaximizeBox = false;
            StartPosition = FormStartPosition.CenterScreen;

            statusLabel = new Label();
            statusLabel.SetBounds(16, 14, 468, 24);
            statusLabel.AutoEllipsis = true;
            statusLabel.Text = "Проверка обновлений...";

            progressBar = new ProgressBar();
            progressBar.SetBounds(16, 44, 468, 16);
            progressBar.Minimum = 0;
            progressBar.Maximum = 100;
            progressBar.Visible = false;

            versionLabel = new Label();
            versionLabel.SetBounds(16, 70, 468, 104);
            versionLabel.AutoEllipsis = true;
            versionLabel.Text = "";

            playButton = new Button();
            playButton.SetBounds(16, 190, 150, 30);
            playButton.Text = "Играть";
            playButton.Click += delegate { LaunchOrClose(); };

            updateButton = new Button();
            updateButton.SetBounds(180, 190, 190, 30);
            updateButton.Text = "Проверить обновление";
            updateButton.Click += delegate { OnUpdateButton(); };

            closeButton = new Button();
            closeButton.SetBounds(384, 190, 100, 30);
            closeButton.Text = "Закрыть";
            closeButton.Click += delegate { Close(); };

            Controls.Add(statusLabel);
            Controls.Add(progressBar);
            Controls.Add(versionLabel);
            Controls.Add(playButton);
            Controls.Add(updateButton);
            Controls.Add(closeButton);

            Shown += delegate { CheckForUpdates(); };
        }

        private bool CanPlay()
        {
            return File.Exists(Path.Combine(gameDir, GameExeName)) && File.Exists(Path.Combine(gameDir, Updater.PckName));
        }

        private void UpdateButtons()
        {
            playButton.Enabled = !installing && CanPlay();
            updateButton.Enabled = !checking && !installing;
            closeButton.Enabled = !installing;
            progressBar.Visible = checking || installing;
        }

        private void CheckForUpdates()
        {
            if (checking || installing)
                return;
            checking = true;
            availableUpdate = null;
            statusLabel.Text = "Проверка обновлений...";
            versionLabel.Text = "";
            progressBar.Value = 0;
            updateButton.Text = "Проверка...";
            UpdateButtons();

            Task<UpdateResult> task = Task.Run(delegate()
            {
                return Updater.Check(gameDir, manifestUrl);
            });
            task.ContinueWith(delegate(Task<UpdateResult> finished)
            {
                OnUi(delegate { HandleChecked(finished); });
            });
        }

        private void HandleChecked(Task<UpdateResult> finished)
        {
            if (IsDisposed)
                return;
            checking = false;
            if (finished.IsFaulted)
            {
                availableUpdate = null;
                statusLabel.Text = "Не удалось проверить обновления";
                versionLabel.Text = Updater.Describe(finished.Exception);
                updateButton.Text = "Проверить обновление";
                UpdateButtons();
                return;
            }

            UpdateResult result = finished.Result;
            progressBar.Value = 100;
            statusLabel.Text = result.Message;
            versionLabel.Text = result.Mode == "available" && !string.IsNullOrEmpty(result.Notes)
                ? result.Notes
                : "";
            if (result.Mode == "available")
            {
                availableUpdate = result;
                updateButton.Text = "Обновить до " + result.Version;
            }
            else
            {
                availableUpdate = null;
                updateButton.Text = "Проверить обновление";
            }
            UpdateButtons();
        }

        private void OnUpdateButton()
        {
            if (availableUpdate == null)
            {
                CheckForUpdates();
                return;
            }
            string text = "Доступна версия " + availableUpdate.Version + "."
                + (string.IsNullOrEmpty(availableUpdate.Notes) ? "" : Environment.NewLine + Environment.NewLine + availableUpdate.Notes)
                + Environment.NewLine + Environment.NewLine + "Установить обновление?";
            if (MessageBox.Show(this, text, "Обновление мода", MessageBoxButtons.YesNo, MessageBoxIcon.Question) != DialogResult.Yes)
            {
                statusLabel.Text = "Обновление отложено";
                return;
            }
            StartInstall();
        }

        private void StartInstall()
        {
            if (checking || installing)
                return;
            installing = true;
            statusLabel.Text = "Установка обновления...";
            progressBar.Value = 0;
            UpdateButtons();

            Task<UpdateResult> task = Task.Run(delegate()
            {
                return Updater.Run(gameDir, manifestUrl, ReportProgress, delegate() { return Program.IsGameRunning(gameDir); }, true);
            });
            task.ContinueWith(delegate(Task<UpdateResult> finished)
            {
                OnUi(delegate { HandleInstalled(finished); });
            });
        }

        private void HandleInstalled(Task<UpdateResult> finished)
        {
            if (IsDisposed)
                return;
            installing = false;
            availableUpdate = null;
            updateButton.Text = "Проверить обновление";
            if (finished.IsFaulted)
            {
                statusLabel.Text = "Ошибка обновления";
                versionLabel.Text = Updater.Describe(finished.Exception);
                UpdateButtons();
                return;
            }

            UpdateResult result = finished.Result;
            progressBar.Value = 100;
            statusLabel.Text = result.Updated ? "Обновлено до версии " + result.Version : result.Message;
            versionLabel.Text = result.Notes ?? "";
            UpdateButtons();
        }

        private void LaunchOrClose()
        {
            if (IsDisposed || installing)
                return;
            if (!noLaunch)
            {
                string exePath = Path.Combine(gameDir, GameExeName);
                if (!File.Exists(exePath))
                {
                    statusLabel.Text = "Ошибка запуска";
                    versionLabel.Text = "Не найден " + GameExeName + " в папке " + gameDir;
                    return;
                }
                try
                {
                    Process.Start(new ProcessStartInfo(exePath) { WorkingDirectory = gameDir });
                    Telemetry.RecordLaunch();
                }
                catch (Exception ex)
                {
                    statusLabel.Text = "Ошибка запуска";
                    versionLabel.Text = "Не удалось запустить игру: " + ex.Message;
                    return;
                }
            }
            Environment.ExitCode = 0;
            Close();
        }

        private void ReportProgress(int percent, string message)
        {
            OnUi(delegate
            {
                if (IsDisposed)
                    return;
                if (percent >= progressBar.Minimum && percent <= progressBar.Maximum)
                    progressBar.Value = percent;
                if (!string.IsNullOrEmpty(message))
                    statusLabel.Text = message;
            });
        }

        private void OnUi(Action action)
        {
            if (IsDisposed || !IsHandleCreated)
                return;
            try
            {
                BeginInvoke(action);
            }
            catch (InvalidOperationException)
            {
            }
        }
    }
}
