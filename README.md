<img width="656" height="422" alt="Screenshot 2026-12-25 122403" src="https://github.com/user-attachments/assets/8f9d42da-0305-445a-b54f-817d8f3cd85d" />

# Kobayashi Maru: SOC Analyst Edition

A no-win incident response simulator for security analysts, written in PowerShell.

You're the on-call SOC analyst. Alerts come in, you decide what to do, and every decision is graded. Each shift ends with an incident that can't be won, only handled well. The name comes from the unwinnable training test in Star Trek.

## What it does

- Draws 5 of 13 incident types each run, in a random order, followed by the finale
- Randomizes attack methods, hostnames, accounts and details, so runs don't repeat
- Shuffles the answers every time, so you can't memorize letters
- Explains why each choice was strong, partly right or wrong
- Brings some mistakes back: an attacker you don't fully remove can return in a later incident
- Maps incidents to MITRE ATT&CK techniques and scores you by area
- Offers a short practice drill when you score low in certain areas
- Keeps a history of your scores, shows your weakest areas, and gets harder as you improve

## Incident types

Phishing, Kerberos credential theft, ransomware, insider threat, cloud credential compromise, business email compromise, supply chain compromise, denial of service, web application attack, lateral movement, OT/ICS safety, malicious OAuth apps, and proactive threat hunting.

## Requirements

- Windows
- Windows PowerShell 5.1 or PowerShell 7
- A normal PowerShell window or Windows Terminal. The timed modes don't work in PowerShell ISE.

It doesn't need administrator rights, extra modules or an internet connection.

## How to run it

1. Open `KobayashiMaru-SOC.ps1` on this page and click the download button.
2. Read through the script before you run it. That's good practice with any script from the internet.
3. Open PowerShell in the folder where you saved it.
4. Run these three commands:

```powershell
Unblock-File .\KobayashiMaru-SOC.ps1
Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned
.\KobayashiMaru-SOC.ps1
```

The second command only affects the PowerShell window you have open. On a work computer, check with your IT team first.

## Choose your shift

| Mode | Time per decision | Alert details |
|---|---|---|
| Training | No limit | Clean |
| Realistic | 45 seconds | Some red herrings |
| 3 AM | 25 seconds | Heavy noise |

New to it? Start with Training, and say yes to the briefing. In the timed modes, letting the clock run out scores zero and counts as a critical miss.

## How you're graded

Passing is meant to be hard. Your score is only part of it: you also need to keep leadership's confidence, keep the environment contained, and avoid critical misses.

| Result | Score | Confidence | Containment | Critical misses |
|---|---|---|---|---|
| Commendation | 92% or more | 85 or more | 45 or more | None |
| Pass | 80% or more | 70 or more | 30 or more | 1 at most |
| Retest | 65% or more | 50 or more | Not counted | 2 at most |
| Fail | Anything else | | | |

## What it saves on your computer

The simulator is a text-based quiz. It doesn't run attacks, scan anything or send data anywhere. It saves two kinds of files:

- `KobayashiMaru-history.json` in your user folder, with your past scores
- A transcript of each run on your Desktop

You can delete them at any time.

## Check the answer shuffle

This confirms that the best answer is equally likely to appear in any position, then exits without starting a game:

```powershell
.\KobayashiMaru-SOC.ps1 -SelfTest
```

## Notes

All companies, people, hostnames and incidents in the simulator are fictional. It's a training aid, not a replacement for your organization's incident response plan.

This is a free fan-made project. It isn't affiliated with or endorsed by the owners of Star Trek.

## Author

Angelo Frammartino, [aframmartino.com](https://aframmartino.com)
