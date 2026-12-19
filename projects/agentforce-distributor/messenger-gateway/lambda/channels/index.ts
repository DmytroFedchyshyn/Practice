// The messengers the gateway serves, by the path their webhook calls: /telegram, later /whatsapp and so on (D-75).
import type { ChannelAdapter, ChannelName } from '../core/channel';
import { slack } from './slack';
import { telegram } from './telegram';
import { whatsapp } from './whatsapp';

export const adaptersByPath: Record<string, ChannelAdapter> = {
    '/telegram': telegram,
    '/whatsapp': whatsapp,
    '/slack': slack
};

export const adaptersByName: Record<ChannelName, ChannelAdapter> = {
    Telegram: telegram,
    WhatsApp: whatsapp,
    Slack: slack
};
