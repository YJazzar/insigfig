import { useState } from 'react'
import { useAuthContext } from './hooks/useAuth';
import { PreLogin } from './pages/PreLogin';

function App() {
  const [session] = useAuthContext();

  if (!session.isSignedIn) {
    return <PreLogin/>
  }

  return <>
    Hello World;
    <code style={{
      whiteSpace: 'pre-wrap'
    }}>
      {JSON.stringify(session, null, 3)}
    </code>
  </>
}

export default App
