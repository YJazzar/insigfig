import { useState } from 'react';
import Button from '../../components/Button';
import { useAuthContext } from '../../hooks/useAuth';
import { useGetRequest, usePostRequest } from '../../hooks/useEndpoint';
import { useQuery } from '@tanstack/react-query';

export function Home() {
    const [session] = useAuthContext();
    const [response, setResponse] = useState<string>();

    const result = useQuery({
        queryKey: ['whoami'],
        queryFn: useGetRequest('/user/whoami_test'),
    });

    return (
        <>
            User: {session.userId}
            <br />
            <Button
                onClick={async () => {
                    console.log('running post registration hooks');
                    const request = await usePostRequest('/user/after_registration')();
                    console.log(request);
                }}
            >
                Test{' '}
            </Button>
            <br />
            Response: <code className="whitespace-pre-wrap">{JSON.stringify(result, null, 2)}</code>
        </>
    );
}
