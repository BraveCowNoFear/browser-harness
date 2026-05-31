param(
    [int]$TimeoutMs = 15000
)

$ErrorActionPreference = 'Stop'

Add-Type -ReferencedAssemblies UIAutomationClient, UIAutomationTypes -TypeDefinition @"
using System;
using System.Diagnostics;
using System.Threading;
using System.Windows.Automation;

public static class EdgeRemoteDebuggingPromptClicker
{
    static readonly string[] PromptNames = new string[] {
        new string(new char[] {(char)26159, (char)21542, (char)20801, (char)35768, (char)36828, (char)31243, (char)35843, (char)35797, (char)63}),
        new string(new char[] {(char)26159, (char)21542, (char)20801, (char)35768, (char)36828, (char)31243, (char)35843, (char)35797, (char)65311}),
        "Allow remote debugging?"
    };

    static readonly string[] AllowNames = new string[] {
        new string(new char[] {(char)20801, (char)35768}),
        "Allow"
    };

    static readonly string[] BrowserProcessNames = new string[] {
        "msedge", "chrome", "chromium", "brave", "helium"
    };

    public static int Run(int timeoutMs)
    {
        DateTime deadline = DateTime.UtcNow.AddMilliseconds(timeoutMs);
        AutomationElement root = AutomationElement.RootElement;
        Condition buttonCondition = new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.Button);

        while (DateTime.UtcNow < deadline)
        {
            try
            {
                AutomationElementCollection windows = root.FindAll(TreeScope.Children, Condition.TrueCondition);
                for (int i = 0; i < windows.Count; i++)
                {
                    AutomationElement window = windows[i];
                    if (!IsBrowserElement(window)) continue;
                    if (!HasPrompt(window)) continue;
                    if (InvokeAllowButton(window, buttonCondition)) return 1;
                }
            }
            catch {}
            Thread.Sleep(200);
        }
        return 0;
    }

    static bool IsBrowserElement(AutomationElement element)
    {
        try
        {
            int pid = element.Current.ProcessId;
            if (pid <= 0) return false;
            string name = Process.GetProcessById(pid).ProcessName.ToLowerInvariant();
            foreach (string browserName in BrowserProcessNames)
            {
                if (name == browserName) return true;
            }
        }
        catch {}
        return false;
    }

    static bool HasPrompt(AutomationElement element)
    {
        try
        {
            string currentName = element.Current.Name;
            foreach (string promptName in PromptNames)
            {
                if (currentName == promptName) return true;
                Condition condition = new PropertyCondition(AutomationElement.NameProperty, promptName);
                if (element.FindFirst(TreeScope.Subtree, condition) != null) return true;
            }
        }
        catch {}
        return false;
    }

    static bool InvokeAllowButton(AutomationElement element, Condition buttonCondition)
    {
        try
        {
            AutomationElementCollection buttons = element.FindAll(TreeScope.Subtree, buttonCondition);
            for (int i = 0; i < buttons.Count; i++)
            {
                AutomationElement button = buttons[i];
                string name = button.Current.Name;
                foreach (string allowName in AllowNames)
                {
                    if (name != allowName) continue;
                    object pattern;
                    if (!button.TryGetCurrentPattern(InvokePattern.Pattern, out pattern)) continue;
                    ((InvokePattern)pattern).Invoke();
                    return true;
                }
            }
        }
        catch {}
        return false;
    }
}
"@

$result = [EdgeRemoteDebuggingPromptClicker]::Run($TimeoutMs)
if ($result -eq 1) {
    Write-Output 'clicked'
} else {
    Write-Output 'not-found'
}
