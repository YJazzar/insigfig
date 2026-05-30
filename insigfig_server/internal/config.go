package internal 


type Config struct { 
	OpenIDProvider OpenIDConfig `json:"OpenIDProvider`
}

type OpenIDConfig struct { 
	ClientID string `json:"ClientName"`
	ClientSecret string `json:"ClientSecret"`
	OAuthDomain string `json:"OAuthDomain"`
	Scope string `json:"Scope"`
}

func ReadConfig(configName string) { 
	
	
	fileContents, err = os.ReadFile("")

}
