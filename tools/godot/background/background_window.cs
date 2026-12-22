// Mostra una finestra dietro a tutte le altre senza attivarla: Godot da solo non lo sa fare. Lo compila tools/godot/godot_bg.sh.
using System;
using System.Runtime.InteropServices;
using System.Threading;

static class BackgroundWindow
{
	[DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr window, IntPtr after, int x, int y, int width, int height, uint flags);
	[DllImport("user32.dll")] static extern bool ShowWindowAsync(IntPtr window, int command);

	static void Main(string[] args)
	{
		var window = (IntPtr)long.Parse(args[0]);
		ShowWindowAsync(window, 4);                                         // SW_SHOWNOACTIVATE
		for (int i = 0; i < 10; i++)
		{
			SetWindowPos(window, (IntPtr)1, 0, 0, 0, 0, 0x4013);            // HWND_BOTTOM, senza spostare, ridimensionare o attivare
			Thread.Sleep(20);
		}
	}
}
