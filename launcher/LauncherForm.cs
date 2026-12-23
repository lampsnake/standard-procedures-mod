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
        private readonly Button retryButton;
        private readonly Button launchButton;
        private readonly Button closeButton;
        private readonly Timer doneTimer;

        public LauncherForm(string gameDir, string manifestUrl, bool noLaunch)
        {
            this.gameDir = Path.GetFullPath(gameDir);
            this.manifestUrl = manifestUrl;
            this.noLaunch = noLaunch;

            Text = "Standard Procedures — обновление мода";
            ClientSize = new Size(480, 174);
            FormBorderStyle = FormBorderStyle.FixedSingle;
            MaximizeBox = false;
            StartPosition = FormStartPosition.CenterScreen;

            statusLabel = new Label();
            statusLabel.SetBounds(16, 14, 448, 22);
            statusLabel.AutoEllipsis = true;
            statusLabel.Text = "Проверка обновлений...";

            progressBar = new ProgressBar();
            progressBar.SetBounds(16, 44, 448, 18);
            progressBar.Minimum = 0;
            progressBar.Maximum = 100;

            // Version and release notes from the last update result.
            versionLabel = new Label();
            versionLabel.SetBounds(16, 70, 448, 46);
            versionLabel.AutoEllipsis = true;

            retryButton = new Button();
            retryButton.SetBounds(16, 130, 140, 28);
            retryButton.Text = "Повторить";
            retryButton.Visible = false;
            retryButton.Click += delegate { StartUpdate(); };

            launchButton = new Button();
            launchButton.SetBounds(168, 130, 150, 28);
            launchButton.Text = "Запустить игру";
            launchButton.Visible = false;
            launchButton.Click += delegate { LaunchOrClose(); };

            closeButton = new Button();
            closeButton.SetBounds(330, 130, 134, 28);
            closeButton.Text = "Закрыть";
            closeButton.Click += delegate { Close(); };

            // Let the result stay on screen for a moment before the game starts.
            doneTimer = new Timer();
            doneTimer.Interval = 800;
            doneTimer.Tick += delegate
            {
                doneTimer.Stop();
                LaunchOrClose();
            };

            Controls.Add(statusLabel);
            Controls.Add(progressBar);
            Controls.Add(versionLabel);
            Controls.Add(retryButton);
            Controls.Add(launchButton);
            Controls.Add(closeButton);

            Shown += delegate { StartUpdate(); };
        }

        private void StartUpdate()
        {
            retryButton.Visible = false;
            launchButton.Visible = false;
            statusLabel.Text = "Проверка обновлений...";
            versionLabel.Text = "";
            progressBar.Value = 0;

            Task<UpdateResult> task = Task.Run(delegate()
            {
                return Updater.Run(gameDir, manifestUrl, ReportProgress, delegate() { return Program.IsGameRunning(gameDir); }, true);
            });
            task.ContinueWith(delegate(Task<UpdateResult> finished)
            {
                OnUi(delegate { HandleFinished(finished); });
            });
        }

        private void HandleFinished(Task<UpdateResult> finished)
        {
            if (IsDisposed)
                return;
            if (finished.IsFaulted)
            {
                ShowError("Не удалось обновить мод: " + Updater.Describe(finished.Exception));
                return;
            }

            UpdateResult result = finished.Result;
            progressBar.Value = 100;
            statusLabel.Text = result.Message;
            string details = "";
            if (!string.IsNullOrEmpty(result.Version))
                details = "Версия " + result.Version;
            if (!string.IsNullOrEmpty(result.Notes))
                details = details.Length > 0 ? details + Environment.NewLine + result.Notes : result.Notes;
            versionLabel.Text = details;
            retryButton.Visible = false;
            launchButton.Visible = false;
            doneTimer.Start();
        }

        private void LaunchOrClose()
        {
            if (IsDisposed)
                return;
            if (!noLaunch)
            {
                string exePath = Path.Combine(gameDir, GameExeName);
                if (!File.Exists(exePath))
                {
                    ShowError("Не найден " + GameExeName + " в папке " + gameDir);
                    return;
                }
                try
                {
                    Process.Start(new ProcessStartInfo(exePath) { WorkingDirectory = gameDir });
                }
                catch (Exception ex)
                {
                    ShowError("Не удалось запустить игру: " + ex.Message);
                    return;
                }
            }
            Environment.ExitCode = 0;
            Close();
        }

        private void ShowError(string message)
        {
            Environment.ExitCode = 1;
            statusLabel.Text = "Ошибка обновления";
            versionLabel.Text = message;
            retryButton.Visible = true;
            launchButton.Visible = !noLaunch && File.Exists(Path.Combine(gameDir, Updater.PckName));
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
