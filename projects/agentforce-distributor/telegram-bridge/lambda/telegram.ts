// The Telegram Bot API calls the bridge makes. The token is part of the URL, so URLs are never logged.
import { splitForTelegram } from './rules';

async function botCall(botToken: string, method: string, body: Record<string, unknown>): Promise<void> {
    const response = await fetch(`https://api.telegram.org/bot${botToken}/${method}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(body),
        signal: AbortSignal.timeout(10_000)
    });
    if (!response.ok) {
        const answer = (await response.json().catch(() => ({}))) as { description?: string };
        throw new Error(`Telegram ${method} failed with ${response.status}: ${answer.description ?? ''}`);
    }
}

/** Plain text, no Markdown: the agent's answers contain characters Markdown would misread. */
export async function sendText(botToken: string, chatId: number, text: string): Promise<void> {
    for (const piece of splitForTelegram(text)) {
        await botCall(botToken, 'sendMessage', { chat_id: chatId, text: piece, link_preview_options: { is_disabled: true } });
    }
}

export async function showTyping(botToken: string, chatId: number): Promise<void> {
    await botCall(botToken, 'sendChatAction', { chat_id: chatId, action: 'typing' }).catch(() => undefined);
}
