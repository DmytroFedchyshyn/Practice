// Secrets and settings from SSM Parameter Store, read once per Lambda container. The owner puts the secrets there with
// scripts/put-secret.sh; none of them is in Git, in the CDK template or in a log.
import { GetParameterCommand, GetParametersCommand, SSMClient } from '@aws-sdk/client-ssm';

const ssm = new SSMClient({});
export const PREFIX = '/distributor/telegram-bridge/';

export interface Secrets {
    botToken: string;
    webhookSecret: string;
    clientId: string;
    clientSecret: string;
    /** For example https://example.my.salesforce.com */
    myDomainUrl: string;
    agentId: string;
}

const NAMES: Record<keyof Secrets, string> = {
    botToken: 'bot-token',
    webhookSecret: 'webhook-secret',
    clientId: 'sf-client-id',
    clientSecret: 'sf-client-secret',
    myDomainUrl: 'sf-my-domain-url',
    agentId: 'sf-agent-id'
};

let cached: Promise<Secrets> | undefined;

export function readSecrets(): Promise<Secrets> {
    cached ??= load().catch((error) => {
        cached = undefined;
        throw error;
    });
    return cached;
}

async function load(): Promise<Secrets> {
    const names = Object.values(NAMES).map((n) => PREFIX + n);
    const { Parameters = [], InvalidParameters = [] } = await ssm.send(
        new GetParametersCommand({ Names: names, WithDecryption: true })
    );
    if (InvalidParameters.length) {
        throw new Error(`Missing parameters: ${InvalidParameters.join(', ')}`);
    }
    const byName = new Map(Parameters.map((p) => [p.Name, p.Value ?? '']));
    const secrets = {} as Secrets;
    for (const [key, name] of Object.entries(NAMES) as Array<[keyof Secrets, string]>) {
        secrets[key] = byName.get(PREFIX + name) ?? '';
    }
    return secrets;
}

let webhookSecret: Promise<string> | undefined;

/** The webhook needs only its own secret, and its role may read nothing else. */
export function readWebhookSecret(): Promise<string> {
    webhookSecret ??= ssm
        .send(new GetParameterCommand({ Name: PREFIX + NAMES.webhookSecret, WithDecryption: true }))
        .then((r) => r.Parameter?.Value ?? '')
        .catch((error) => {
            webhookSecret = undefined;
            throw error;
        });
    return webhookSecret;
}
