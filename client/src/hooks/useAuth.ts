import { useEffect } from 'react';
import { date } from 'zod';
import create from 'zustand';
import { GetCurrentSession } from '../authentication/AuthHelper';
import { KratosSession } from '../authentication/AuthTypes';

/** The session type stored in the zustand state */
export interface AuthContextState {
    expires_at?: string;
    userId?: string;
    isSignedIn: boolean;
    logoutUrl?: string;
    __rawSession?: KratosSession;
}

/** Used to initialize the zustand store. Only contains an empty state, assumes no one is logged in */
let defaultState: AuthContextState = {
    expires_at: undefined,
    userId: undefined,
    isSignedIn: false,
    logoutUrl: undefined,
    __rawSession: undefined,
};

/** zustand session store type */
interface AuthStoreType {
    state: AuthContextState;
    // setRawState: (newState: AuthContextState) => void;
    setKratosSession: (session: KratosSession) => void;
}

/** The zustand store to hold session data */
const useAuthStore = create<AuthStoreType>((set) => ({
    state: defaultState,
    // setRawState: (newState) => set({ state: newState }),
    setKratosSession: (session) => set({ state: getStateFromSession(session) }),
}));

/**
 * Helper function that transforms a KratosSession type to an AuthContextState type 
 * @param session The Kratos Session we just got access to
 * @returns the transformed auth context state
 */
function getStateFromSession(session: KratosSession): AuthContextState {
    return {
        expires_at: session.expires_at,
        isSignedIn: session.active ?? false,
        userId: session.id,
        __rawSession: session,
    };
}

/**
 * Global state (ik ik this is bad) used to throttle how many time the whoami endpoint
 * is called when components are being mounted
 */
let lastWhoAmICheck: number | undefined;

export type AuthContextType = [state: AuthContextState, setState: (val: KratosSession) => void];

/**
 * A hook that returns the session info, and a way to set the session from a KratosSession object
 * @returns [session: AuthContextState, setSession: (val: KratosSession) => void];
 */
export function useAuthContext(): AuthContextType {
    const [authState, setSession] = useAuthStore((store) => [store.state, store.setKratosSession]);

    useEffect(() => {
        console.log('last recorded val: ' + lastWhoAmICheck);
        if (!isSessionActive(authState) && shouldCallWhoAmI(lastWhoAmICheck)) {
            GetCurrentSession(setSession, () => {
                console.log('No user is logged in');
            });
            console.log('date recorded: ' + Date.now());
            lastWhoAmICheck = Date.now();
        }
    }, []);

    return [authState, setSession];
}

/**
 * Helper function to check if the current session (passed in the from the zustand store) is active
 * @param session The current session stored in the zustand auth state
 * @returns true/false 
 */
function isSessionActive(session: AuthContextState): boolean {
    if (!session.expires_at || !session.isSignedIn) {
        return false;
    }

    if (Date.parse(session.expires_at) > Date.now()) {
        return false;
    }

    return true;
}


/**  
 * Helper function. Checks if lastWhoAmICheck is within 5 seconds.
 * If yes, then it'll return false to indicate that we probably don't need to check it again
 * @param lastWhoAmICheck 
 * @returns 
 */
function shouldCallWhoAmI(lastWhoAmICheck?: number) {
    if (!lastWhoAmICheck) {
        return true;
    }

    const fiveSecondsInThePast = Date.now() - 5000; // time - 5000ms
    if (fiveSecondsInThePast < lastWhoAmICheck) {
        return false;
    }

    return true;
}
