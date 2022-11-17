import Config from '../config';
import { RegisterFormData, KratosGenericError, FlowResponse, FlowSuccessComplete, KratosSession, LoginFormData, KratosUiText } from './AuthTypes';

// Step 0: Confirm you don't have a flow already. If you do, make sure it's valid and not expired yet
export function ShouldGetNewFlow(currFlow?: FlowResponse): boolean {
    if (currFlow && currFlow.id) {
        // If the flow is not expired, return false because there is no need to get a new flow
        if (Date.now() < Date.parse(currFlow.expires_at)) {
            return false;
        }
    }

    return true;
}


// Step 1: Start the login flow
export async function StartFlow(type: 'login' | 'registration'): Promise<FlowResponse> {
    let url;
    if (type === 'login') {
        url = Config.Kratos.authBaseAddress + Config.Kratos.startLoginEP;
    } else {
        url = Config.Kratos.authBaseAddress + Config.Kratos.startRegisterEP;
    }

    let response = await fetch(url, {
        method: 'GET',
        credentials: 'include',
        headers: new Headers({ Accept: 'application/json' }),
    });

    if (!response.ok) {
        let errorMsg = getKratosErrorMessage((await response.json()) as KratosGenericError);
        return Promise.reject(errorMsg);
    }

    let result = (await response.json()) as FlowResponse;

    return result;
}

// Step 2: Use the login flow to login
export async function SubmitLogin(
    flowContext: FlowResponse,
    user: LoginFormData
): Promise<{ ok?: FlowSuccessComplete; genericErr?: KratosGenericError; flowErr?: FlowResponse }> {
    const csrf_token = getCRSFToken(flowContext);
    if (!csrf_token) {
        return Promise.reject('No CSRF token provided in flow');
    }

    const body = {
        csrf_token,
        method: 'password',
        password: user.password,
        identifier: user.username,
    };

    try {
        let response = await fetch(flowContext.ui.action, {
            method: flowContext.ui.method,
            credentials: 'include',
            headers: new Headers({
                Accept: 'application/json',
                'Content-Type': 'application/json',
            }),
            body: JSON.stringify(body),
        });

        if (response.ok) {
            return { ok: await response.json() };
        }

        if (response.status === 400) {
            return { flowErr: await response.json() };
        }

        if (response.status === 410 || response.status === 500) {
            return { genericErr: await response.json() };
        }

        if (response.status === 422) {
            return { genericErr: { error: await response.json() } };
        }

        return { genericErr: await response.json() };
    } catch {
        // In case of a network error, return undefined
        return Promise.reject();
    }
}

export async function SubmitRegistration(
    flowContext: FlowResponse,
    user: RegisterFormData
): Promise<{ ok?: FlowSuccessComplete; genericErr?: KratosGenericError; flowErr?: FlowResponse }> {
    const csrf_token = getCRSFToken(flowContext);
    if (!csrf_token) {
        return Promise.reject('No CSRF token provided in flow');
    }

    const body = {
        csrf_token,
        method: 'password',
        password: user.password,
        traits: {
            username: user.username,
            email: user.email,
        },
    };

    try {
        let response = await fetch(flowContext.ui.action, {
            method: flowContext.ui.method,
            credentials: 'include',
            headers: new Headers({
                Accept: 'application/json',
                'Content-Type': 'application/json',
            }),
            body: JSON.stringify(body),
        });

        if (response.ok) {
            return { ok: await response.json() };
        }

        if (response.status === 400) {
            return { flowErr: await response.json() };
        }

        if (response.status === 410 || response.status === 500) {
            return { genericErr: await response.json() };
        }

        if (response.status === 422) {
            return { genericErr: { error: await response.json() } };
        }

        return { genericErr: await response.json() };
    } catch (error) {
        // In case of a network error, return undefined
        return Promise.reject(error);
    }
}

function getCRSFToken(flowContext: FlowResponse): string | undefined {
    return flowContext.ui.nodes.find((el) => el.attributes.name === 'csrf_token')?.attributes.value;
}

function getKratosErrorMessage(error: KratosGenericError) {
    return error.error.message;
}

function ParseMessageObj(messages: KratosUiText[]): string[] {
    return messages.map(msg =>msg.context?.reason ?? msg.text);
}

export function ParseKratosFlowError(flowError: FlowResponse): string[] {
    let arr = ParseMessageObj(flowError.ui.messages ?? []);
    arr.push(...flowError.ui.nodes.flatMap((node) => ParseMessageObj(node.messages)))
    return arr;
}

export async function GetCurrentSession(onSuccess: (_: KratosSession) => void, onFailure: (_: KratosGenericError) => void) {
    const url = Config.Kratos.authBaseAddress + Config.Kratos.whoAmIEP;
    let response = await fetch(url, {
        method: 'GET',
        credentials: 'include',
        headers: new Headers({
            Accept: 'application/json',
            'Content-Type': 'application/json',
        }),
    });

    if (response.ok) {
        let body = (await response.json()) as KratosSession;
        onSuccess(body);
    } else {
        let body = (await response.json()) as KratosGenericError;
        onFailure(body);
    }
}

export async function getLogoutUrl(): Promise<{ logout_token?: string; logout_url?: string; err?: KratosGenericError }> {
    const url = Config.Kratos.authBaseAddress + Config.Kratos.startLogoutEP;
    let response = await fetch(url, {
        method: 'GET',
        credentials: 'include',
        headers: new Headers({
            Accept: 'application/json',
            'Content-Type': 'application/json',
        }),
    });

    if (response.ok) {
        let body = await response.json();
        return body;
    } else {
        let body = (await response.json()) as KratosGenericError;
        return { err: body };
    }
}

export async function completeLogout(url: string) {
    let response = await fetch(url, {
        method: 'GET',
        credentials: 'include',
        headers: new Headers({
            Accept: 'application/json',
            'Content-Type': 'application/json',
        }),
    });

    if (response.ok) {
        return; // Empty response body
    } else if (response.status === 500) {
        let body = (await response.json()) as KratosGenericError;
        return { err: body };
    }
}
