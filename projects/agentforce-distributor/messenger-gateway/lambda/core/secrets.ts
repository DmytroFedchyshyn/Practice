// Settings and secrets from SSM Parameter Store, read once per Lambda container (D-75):
//   /distributor/messenger-gateway/salesforce/...   the one Salesforce connection, shared by every channel
//   /distributor/messenger-gateway/<channel>/...    each messenger's own token and webhook secret
// The owner puts secrets there with scripts/put-secret.sh; none of them is in Git, in the CDK template or in a log.
import { GetParametersCommand, SSMClient } from '@aws-sdk/client-ssm';

const ssm = new SSMClient({});
export const PREFIX = '/distributor/messenger-gateway/';

export interface SalesforceSettings {
    clientId: string;
    clientSecret: string;
    /** For example https://example.my.salesforce.com */
    myDomainUrl: string;
    agentId: string;
}

const cache = new Map<string, Promise<Record<string, string>>>();

/** Reads parameters below one folder, for example "salesforce" or "telegram", and caches them. */
export function readFolder(folder: string, names: string[]): Promise<Record<string, string>> {
    const key = `${folder}:${names.join(',')}`;
    let pending = cache.get(key);
    if (!pending) {
        pending = load(folder, names).catch((error) => {
            cache.delete(key);
            throw error;
        });
        cache.set(key, pending);
    }
    return pending;
}

async function load(folder: string, names: string[]): Promise<Record<string, string>> {
    const full = names.map((n) => `${PREFIX}${folder}/${n}`);
    const { Parameters = [], InvalidParameters = [] } = await ssm.send(
        new GetParametersCommand({ Names: full, WithDecryption: true })
    );
    if (InvalidParameters.length) {
        throw new Error(`Missing parameters: ${InvalidParameters.join(', ')}`);
    }
    const values: Record<string, string> = {};
    for (const name of names) {
        values[name] = Parameters.find((p) => p.Name === `${PREFIX}${folder}/${name}`)?.Value ?? '';
    }
    return values;
}

export async function readSalesforce(): Promise<SalesforceSettings> {
    const v = await readFolder('salesforce', ['client-id', 'client-secret', 'my-domain-url', 'agent-id']);
    return { clientId: v['client-id'], clientSecret: v['client-secret'], myDomainUrl: v['my-domain-url'], agentId: v['agent-id'] };
}
