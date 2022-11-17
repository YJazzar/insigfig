import Config from '../config';

type GetEndPoint = '/health_check' | '/user/whoami_test';

/**
 * A convenient way to make a function that handles network requests
 * @param endPointName The GET endpoint that should be called
 * @returns A function that will make the request when invoked
 */
export function useGetRequest<T>(endPointName: GetEndPoint): () => Promise<T> {
    let url = Config.Backend.address + endPointName;
    return async () => await createGetRequest(url) as T;
}

// Helper function that runs the actual get request through fetch
async function createGetRequest(url: string) {
    const response = await fetch(url, {
        method: 'GET',
        credentials: 'include',
        headers: new Headers({
            Accept: 'application/json',
            'Content-Type': 'application/json',
        }),
    });

    if (!response.ok) {
        throw new Error('Failed to complete request');
    }
 
    return await response.json();
}
