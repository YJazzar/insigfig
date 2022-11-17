import { createContext, ReactElement, useContext, useEffect, useMemo, useState } from 'react';
import { getCurrentSession } from './AuthHelper';
import { KratosSession } from './AuthTypes';

export interface AuthContextState {
    expires_at?: string;
    userId?: string;
    isSignedIn: boolean;
    logoutUrl?: string;
    __rawSession?: KratosSession;
}

let defaultState: AuthContextState = {
    expires_at: undefined,
    userId: undefined,
    isSignedIn: false,
    logoutUrl: undefined,
    __rawSession: undefined,
};

export type AuthContextType = [state: AuthContextState, setState: (val: KratosSession) => void];

const AppContext = createContext<AuthContextType>([
    defaultState,
    () => {
        console.error('AuthContext was not initialized properly');
    },
]);

export function AppAuthContextProvider(props: { children: ReactElement[] }): JSX.Element {
    const [authState, setAuthState] = useState<AuthContextState>(defaultState);

    const setAuthStateWrapper = (session: KratosSession) => {
        setAuthState({
            expires_at: session.expires_at,
            isSignedIn: session.active ?? false,
            userId: session.id,
            __rawSession: session,
        });
    };

    const initialState: AuthContextType = useMemo(() => [authState, setAuthStateWrapper], [authState]);

    return <AppContext.Provider value={initialState}>{props.children}</AppContext.Provider>;
}

export function useAuthContext(checkCurrentSession?: boolean): AuthContextType{
    let [authContext, setAuthContext] = useContext(AppContext);

    useEffect(() => {
        if (checkCurrentSession && !isSessionActive(authContext)) {
            getCurrentSession(setAuthContext, (val) => {
                console.log('No user is logged in');
            });
        }
    }, []);

    return [authContext, setAuthContext];
}

export function isSessionActive(session: AuthContextState) {
    if (!session.expires_at || !session.isSignedIn) {
        return false;
    }

    if (Date.parse(session.expires_at) > Date.now()) {
        return false;
    }

    return true;
}
