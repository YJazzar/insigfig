import { useState } from 'react';
import Button from '../../components/Button';
import { useAuthContext } from '../../hooks/useAuth';

export function Home() {
    const [session] = useAuthContext();
    const [response, setResponse] = useState<string>();

    const click = async () => {
        let res = await fetch('http://127.0.0.1:5678/user/whoami_test', {
            method: 'GET',
            credentials: 'include',
            headers: new Headers({
                Accept: 'application/json',
                'Content-Type': 'application/json',
            }),
        });

        setResponse(await res.json());
    };

    return (
        <>
            User: {session.userId}
            <br />
            <Button onClick={click}>Test </Button>
            <br />
            Response: <code className="whitespace-pre-wrap">{JSON.stringify(response, null, 2)}</code>
        </>
    );
}
