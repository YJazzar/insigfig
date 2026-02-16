import Config from '../config';

type GetEndPoint = '/health_check' | '/user/whoami_test';
type PostEndPoint = '/user/after_registration';

/**
 * A convenient way to make a function that handles network requests
 * @param endPointName The GET endpoint that should be called
 * @returns A function that will make the request when invoked
 */
export function useGetRequest<T>(endPointName: GetEndPoint): () => Promise<T> {
    let url = Config.Backend.address + endPointName;
    return async () => (await createRequest(url, 'GET')) as T;
}

/**
 * A convenient way to make a function that handles network requests
 * @param endPointName The GET endpoint that should be called
 * @returns A function that will make the request when invoked
 */
 export function usePostRequest<T>(endPointName: PostEndPoint): () => Promise<T> {
    let url = Config.Backend.address + endPointName;
    return async () => (await createRequest(url, 'POST')) as T;
}


// Helper function that runs the actual get request through fetch
async function createRequest(url: string, method: 'GET' | 'POST') {
    const response = await fetch(url, {
        method: method,
        credentials: 'include',
        headers: new Headers({
            Accept: 'application/json',
            'Content-Type': 'application/json',
        }),
    });

    if (!response.ok) {
        let error_details = await response.json();
        console.error(error_details);

        throw new Error('Failed to complete request');
    }

    return await response.json();
}
